//! Pure Rust Dataview-lite query engine for ` ```dataview ` fenced blocks.
//!
//! Supports:
//! - `LIST` (lists matching notes as clickable links)
//! - `TABLE field1, field2, ...` (renders frontmatter fields in a table)
//! - `TASK` (lists `- [ ]` / `- [x]` tasks from matching notes)
//!
//! Optional clauses:
//! - `FROM #tag` or `FROM "folder"`
//! - `WHERE field = "value"` / `WHERE completed` / `WHERE !completed`
//! - `SORT file.name ASC|DESC` (or any frontmatter field)
//! - `LIMIT N`

use std::collections::HashMap;

use jiyue_md::frontmatter;

/// A lightweight note snapshot passed into [`execute`].
#[derive(Clone, Debug)]
pub struct DvNote<'a> {
    pub path: &'a str,
    pub title: &'a str,
    pub body: &'a str,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum QueryKind {
    List,
    Table(Vec<String>),
    Task,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum FromClause {
    Tag(String),
    Folder(String),
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum WhereClause {
    Completed(bool),
    FieldEquals { field: String, value: String },
    FieldContains { field: String, value: String },
    FieldExists(String),
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SortClause {
    pub field: String,
    pub desc: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Query {
    pub kind: QueryKind,
    pub from: Vec<FromClause>,
    pub wheres: Vec<WhereClause>,
    pub sort: Option<SortClause>,
    pub limit: Option<usize>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct DvTask {
    pub note_title: String,
    pub text: String,
    pub completed: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum QueryResult {
    List(Vec<String>),
    Table {
        headers: Vec<String>,
        rows: Vec<(String, Vec<String>)>,
    },
    Tasks(Vec<DvTask>),
}

/// Returns `true` when a fenced code block starts with ```` ```dataview ```` (or `~~~dataview`).
pub fn is_dataview_block(block: &str) -> bool {
    let first = block.lines().next().unwrap_or("").trim_start();
    let rest = first
        .strip_prefix("```")
        .or_else(|| first.strip_prefix("~~~"));
    let Some(lang) = rest else {
        return false;
    };
    let lang = lang.trim_start_matches('`').trim_start_matches('~').trim();
    lang.eq_ignore_ascii_case("dataview")
}

/// Extracts the inner body of a fenced dataview block (without fence lines).
pub fn block_body(block: &str) -> &str {
    let Some(after_open) = block.find('\n').map(|i| i + 1) else {
        return "";
    };
    let rest = &block[after_open..];
    if let Some(pos) = rest.rfind('\n') {
        let last = rest[pos + 1..].trim();
        if last.len() >= 3 && (last.bytes().all(|b| b == b'`') || last.bytes().all(|b| b == b'~')) {
            return &rest[..pos];
        }
    }
    rest
}

/// Parses a Dataview-lite query string (supports both multi-line and single-line clauses).
pub fn parse(src: &str) -> Result<Query, String> {
    let mut kind: Option<QueryKind> = None;
    let mut from = Vec::new();
    let mut wheres = Vec::new();
    let mut sort = None;
    let mut limit = None;

    // Split single-line queries (`LIST FROM #tag SORT file.name DESC`) into logical clause lines.
    let mut logical_lines: Vec<String> = Vec::new();
    for raw in src.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with("//") {
            continue;
        }
        let mut cur = line.to_string();
        for kw in [" FROM ", " WHERE ", " SORT ", " LIMIT "] {
            let upper = cur.to_ascii_uppercase();
            if let Some(pos) = upper.find(kw) {
                let tail = cur[pos + 1..].to_string();
                cur.truncate(pos);
                logical_lines.push(cur.trim().to_string());
                cur = tail;
            }
        }
        if !cur.trim().is_empty() {
            logical_lines.push(cur.trim().to_string());
        }
    }

    for line in logical_lines {
        let line = line.as_str();
        let upper = line.to_ascii_uppercase();
        if kind.is_none() {
            if upper == "LIST" || upper.starts_with("LIST ") {
                kind = Some(QueryKind::List);
                continue;
            }
            if upper == "TASK" || upper.starts_with("TASK ") {
                kind = Some(QueryKind::Task);
                continue;
            }
            if upper.starts_with("TABLE") {
                let rest = line[5..].trim();
                let cols: Vec<String> = rest
                    .split(',')
                    .map(|c| c.trim().to_string())
                    .filter(|c| !c.is_empty())
                    .collect();
                kind = Some(QueryKind::Table(cols));
                continue;
            }
            return Err(format!("Unsupported query: {line}"));
        }

        if let Some(rest) = strip_kw(line, "FROM") {
            let arg = rest.trim();
            if let Some(tag) = arg.strip_prefix('#') {
                from.push(FromClause::Tag(tag.trim().to_ascii_lowercase()));
            } else {
                let folder = arg.trim_matches('"').trim_matches('\'').trim_matches('/');
                if !folder.is_empty() {
                    from.push(FromClause::Folder(folder.to_ascii_lowercase()));
                }
            }
        } else if let Some(rest) = strip_kw(line, "WHERE") {
            let cond = rest.trim();
            if cond.eq_ignore_ascii_case("!completed") {
                wheres.push(WhereClause::Completed(false));
            } else if cond.eq_ignore_ascii_case("completed") {
                wheres.push(WhereClause::Completed(true));
            } else if let Some((l, r)) = cond.split_once('=') {
                wheres.push(WhereClause::FieldEquals {
                    field: l.trim().to_ascii_lowercase(),
                    value: r.trim().trim_matches('"').trim_matches('\'').to_string(),
                });
            } else if let Some(pos) = cond.to_ascii_lowercase().find(" contains ") {
                let field = cond[..pos].trim().to_ascii_lowercase();
                let value = cond[pos + 10..]
                    .trim()
                    .trim_matches('"')
                    .trim_matches('\'')
                    .to_string();
                wheres.push(WhereClause::FieldContains { field, value });
            } else if !cond.is_empty() {
                wheres.push(WhereClause::FieldExists(cond.to_ascii_lowercase()));
            }
        } else if let Some(rest) = strip_kw(line, "SORT") {
            let mut parts = rest.split_whitespace();
            if let Some(field) = parts.next() {
                let desc = parts
                    .next()
                    .is_some_and(|dir| dir.eq_ignore_ascii_case("DESC"));
                sort = Some(SortClause {
                    field: field.to_ascii_lowercase(),
                    desc,
                });
            }
        } else if let Some(rest) = strip_kw(line, "LIMIT")
            && let Ok(n) = rest.trim().parse::<usize>()
        {
            limit = Some(n);
        }
    }

    Ok(Query {
        kind: kind.ok_or_else(|| "Empty dataview query".to_string())?,
        from,
        wheres,
        sort,
        limit,
    })
}

fn strip_kw<'a>(line: &'a str, kw: &str) -> Option<&'a str> {
    if line.len() > kw.len()
        && line[..kw.len()].eq_ignore_ascii_case(kw)
        && line.as_bytes()[kw.len()].is_ascii_whitespace()
    {
        Some(&line[kw.len()..])
    } else {
        None
    }
}

/// Extracts simple `key: value` frontmatter pairs (lowercased keys).
fn parse_props(body: &str) -> HashMap<String, String> {
    let mut map = HashMap::new();
    let (fm_opt, body_start) = frontmatter::split(body);
    let Some(_) = fm_opt else {
        return map;
    };
    let fm = &body[..body_start];
    for line in fm.lines() {
        let t = line.trim();
        if t.is_empty() || t.starts_with('#') || t.starts_with('-') {
            continue;
        }
        if let Some((k, v)) = t.split_once(':') {
            let val = v.trim().trim_matches('"').trim_matches('\'').to_string();
            if !k.trim().is_empty() {
                map.insert(k.trim().to_ascii_lowercase(), val);
            }
        }
    }
    map
}

fn note_has_tag(body: &str, props: &HashMap<String, String>, tag: &str) -> bool {
    if let Some(t) = props.get("tags")
        && t.to_ascii_lowercase()
            .split(|c: char| c == ',' || c == '[' || c == ']' || c.is_whitespace())
            .any(|x| x.trim_start_matches('#') == tag)
    {
        return true;
    }
    let needle = format!("#{tag}");
    let lower = body.to_ascii_lowercase();
    let mut search = 0;
    while let Some(p) = lower[search..].find(&needle) {
        let abs = search + p;
        let prev_ok = abs == 0 || !lower.as_bytes()[abs - 1].is_ascii_alphanumeric();
        let after = abs + needle.len();
        let next_ok = after >= lower.len()
            || !matches!(lower.as_bytes()[after], b'a'..=b'z' | b'0'..=b'9' | b'_' | b'-');
        if prev_ok && next_ok {
            return true;
        }
        search = abs + needle.len();
    }
    false
}

/// Runs a parsed Dataview-lite query against the snapshotted vault notes.
pub fn execute(query: &Query, notes: &[DvNote<'_>]) -> QueryResult {
    let mut matched: Vec<(&DvNote<'_>, HashMap<String, String>)> = Vec::new();
    for note in notes {
        let props = parse_props(note.body);
        if !query.from.is_empty() {
            let ok = query.from.iter().any(|f| match f {
                FromClause::Tag(tag) => note_has_tag(note.body, &props, tag),
                FromClause::Folder(folder) => {
                    let p = note.path.to_ascii_lowercase();
                    p.starts_with(&format!("{folder}/"))
                }
            });
            if !ok {
                continue;
            }
        }
        let where_ok = query.wheres.iter().all(|w| match w {
            WhereClause::Completed(_) => true, // applied per-task
            WhereClause::FieldEquals { field, value } => {
                let got = if field == "file.name" {
                    note.title
                } else {
                    props.get(field).map(String::as_str).unwrap_or("")
                };
                got.eq_ignore_ascii_case(value)
            }
            WhereClause::FieldContains { field, value } => {
                let got = if field == "file.name" {
                    note.title
                } else {
                    props.get(field).map(String::as_str).unwrap_or("")
                };
                got.to_ascii_lowercase()
                    .contains(&value.to_ascii_lowercase())
            }
            WhereClause::FieldExists(field) => props.contains_key(field),
        });
        if where_ok {
            matched.push((note, props));
        }
    }

    if let Some(sort) = &query.sort {
        matched.sort_by(|(na, pa), (nb, pb)| {
            let ka = if sort.field == "file.name" {
                na.title.to_ascii_lowercase()
            } else {
                pa.get(&sort.field)
                    .cloned()
                    .unwrap_or_default()
                    .to_ascii_lowercase()
            };
            let kb = if sort.field == "file.name" {
                nb.title.to_ascii_lowercase()
            } else {
                pb.get(&sort.field)
                    .cloned()
                    .unwrap_or_default()
                    .to_ascii_lowercase()
            };
            if sort.desc { kb.cmp(&ka) } else { ka.cmp(&kb) }
        });
    } else {
        matched.sort_by_key(|(n, _)| n.title.to_ascii_lowercase());
    }

    let limit = query.limit.unwrap_or(50);

    match &query.kind {
        QueryKind::List => QueryResult::List(
            matched
                .into_iter()
                .take(limit)
                .map(|(n, _)| n.title.to_string())
                .collect(),
        ),
        QueryKind::Table(cols) => {
            let mut headers = Vec::with_capacity(cols.len() + 1);
            headers.push("File".to_string());
            headers.extend(cols.iter().cloned());
            let rows = matched
                .into_iter()
                .take(limit)
                .map(|(n, props)| {
                    let vals = cols
                        .iter()
                        .map(|c| {
                            props
                                .get(&c.to_ascii_lowercase())
                                .cloned()
                                .unwrap_or_default()
                        })
                        .collect();
                    (n.title.to_string(), vals)
                })
                .collect();
            QueryResult::Table { headers, rows }
        }
        QueryKind::Task => {
            let filter_completed = query.wheres.iter().find_map(|w| match w {
                WhereClause::Completed(b) => Some(*b),
                _ => None,
            });
            let mut tasks = Vec::new();
            'outer: for (note, _) in matched {
                let mut in_fence = false;
                for line in note.body.lines() {
                    let t = line.trim_start();
                    if t.starts_with("```") || t.starts_with("~~~") {
                        in_fence = !in_fence;
                        continue;
                    }
                    if in_fence {
                        continue;
                    }
                    let rest = t
                        .strip_prefix("- ")
                        .or_else(|| t.strip_prefix("* "))
                        .or_else(|| t.strip_prefix("+ "));
                    let Some(after) = rest else {
                        continue;
                    };
                    let (completed, text) = if let Some(x) = after.strip_prefix("[ ] ") {
                        (false, x.trim())
                    } else if let Some(x) = after
                        .strip_prefix("[x] ")
                        .or_else(|| after.strip_prefix("[X] "))
                    {
                        (true, x.trim())
                    } else {
                        continue;
                    };
                    if let Some(want) = filter_completed
                        && completed != want
                    {
                        continue;
                    }
                    tasks.push(DvTask {
                        note_title: note.title.to_string(),
                        text: text.to_string(),
                        completed,
                    });
                    if tasks.len() >= limit {
                        break 'outer;
                    }
                }
            }
            QueryResult::Tasks(tasks)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_dataview_fences() {
        assert!(is_dataview_block("```dataview\nLIST\n```"));
        assert!(is_dataview_block("~~~DATAVIEW\nTASK\n~~~"));
        assert!(!is_dataview_block("```rust\nfn main() {}\n```"));
    }

    #[test]
    fn runs_list_table_and_task_queries() {
        let notes = [
            DvNote {
                path: "projects/alpha.md",
                title: "Alpha",
                body: "---\nstatus: active\ntags: [project]\n---\n- [ ] Ship v1\n- [x] Spec\n",
            },
            DvNote {
                path: "projects/beta.md",
                title: "Beta",
                body: "---\nstatus: done\n---\n#project\n- [x] Launch\n",
            },
        ];

        let q = parse("LIST FROM #project SORT file.name DESC").unwrap();
        assert_eq!(
            execute(&q, &notes),
            QueryResult::List(vec!["Beta".into(), "Alpha".into()])
        );

        let q = parse("TABLE status FROM \"projects\" WHERE status = \"active\"").unwrap();
        assert_eq!(
            execute(&q, &notes),
            QueryResult::Table {
                headers: vec!["File".into(), "status".into()],
                rows: vec![("Alpha".into(), vec!["active".into()])],
            }
        );

        let q = parse("TASK FROM #project WHERE !completed").unwrap();
        assert_eq!(
            execute(&q, &notes),
            QueryResult::Tasks(vec![DvTask {
                note_title: "Alpha".into(),
                text: "Ship v1".into(),
                completed: false,
            }])
        );
    }
}
