//! Vault Insights & Analytics (Noteriv parity):
//! Summarizes note count, word/char totals, top tags, total links, orphan notes, broken links,
//! and most-connected hub notes with clickable jump rows.

use std::collections::{HashMap, HashSet};

use gpui::{
    AnyElement, Context, FontWeight, MouseButton, MouseDownEvent, SharedString, div, prelude::*, px,
};

use crate::RustdianApp;
use crate::ui::icons::icon;
use crate::ui::widgets::controls::{ButtonKind, button};

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct VaultStats {
    pub note_count: usize,
    pub total_words: usize,
    pub total_chars: usize,
    pub avg_words: usize,
    pub total_links: usize,
    pub top_tags: Vec<(String, usize)>,
    pub orphans: Vec<(usize, String)>,
    pub broken_links: Vec<(usize, String, String)>,
    pub hubs: Vec<(usize, String, usize)>,
}

pub fn compute_stats<F>(notes: &[(String, String, Vec<String>)], extract_links: F) -> VaultStats
where
    F: Fn(&str) -> Vec<String>,
{
    let note_count = notes.len();
    let mut total_words = 0usize;
    let mut total_chars = 0usize;
    let mut tag_counts: HashMap<String, usize> = HashMap::new();
    let mut titles_lower: HashSet<String> = HashSet::new();
    let mut out_count = vec![0usize; note_count];
    let mut in_count = vec![0usize; note_count];
    let mut title_to_idx: HashMap<String, usize> = HashMap::new();

    for (idx, (title, content, tags)) in notes.iter().enumerate() {
        titles_lower.insert(title.to_lowercase());
        title_to_idx.insert(title.to_lowercase(), idx);
        total_words += content.split_whitespace().count();
        total_chars += content.chars().filter(|c| !c.is_whitespace()).count();
        for tag in tags {
            *tag_counts.entry(tag.clone()).or_insert(0) += 1;
        }
    }

    let mut total_links = 0usize;
    let mut broken_links = Vec::new();
    for (idx, (title, content, _)) in notes.iter().enumerate() {
        for link in extract_links(content) {
            let target = link
                .split('|')
                .next()
                .unwrap_or("")
                .split('#')
                .next()
                .unwrap_or("")
                .trim();
            if target.is_empty() {
                continue;
            }
            total_links += 1;
            out_count[idx] += 1;
            let key = target.to_lowercase();
            if let Some(&target_idx) = title_to_idx.get(&key) {
                if target_idx != idx {
                    in_count[target_idx] += 1;
                }
            } else if !titles_lower.contains(&key) {
                broken_links.push((idx, title.clone(), target.to_string()));
            }
        }
    }

    let mut top_tags: Vec<(String, usize)> = tag_counts.into_iter().collect();
    top_tags.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    top_tags.truncate(12);

    let mut orphans = Vec::new();
    let mut hubs = Vec::new();
    for (idx, (title, _, _)) in notes.iter().enumerate() {
        let deg = out_count[idx] + in_count[idx];
        if deg == 0 {
            orphans.push((idx, title.clone()));
        } else {
            hubs.push((idx, title.clone(), deg));
        }
    }
    hubs.sort_by(|a, b| b.2.cmp(&a.2).then_with(|| a.1.cmp(&b.1)));
    hubs.truncate(10);
    broken_links.truncate(20);

    let avg_words = total_words.checked_div(note_count).unwrap_or(0);

    VaultStats {
        note_count,
        total_words,
        total_chars,
        avg_words,
        total_links,
        top_tags,
        orphans,
        broken_links,
        hubs,
    }
}

pub fn extract_wikilinks(content: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut search = 0;
    while let Some(open) = content[search..].find("[[") {
        let start = search + open + 2;
        let Some(rel_close) = content[start..].find("]]") else {
            break;
        };
        let inner = content[start..start + rel_close].trim();
        if !inner.is_empty() {
            out.push(inner.to_string());
        }
        search = start + rel_close + 2;
    }
    out
}

#[derive(Clone, Debug, Default)]
pub struct InsightsState {
    pub open: bool,
    pub stats: VaultStats,
}

impl InsightsState {
    pub fn close(&mut self) {
        self.open = false;
    }
}

pub fn open_insights(app: &mut RustdianApp, cx: &mut Context<RustdianApp>) {
    let data: Vec<(String, String, Vec<String>)> = app
        .vault
        .notes
        .iter()
        .map(|n| (n.title.clone(), n.content().to_string(), n.tags.clone()))
        .collect();
    let stats = compute_stats(&data, extract_wikilinks);
    app.insights = InsightsState { open: true, stats };
    cx.notify();
}

pub fn render_overlay(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    use crate::i18n::tr;
    let t = app.theme;
    let s = &app.insights.stats;

    let metric = |label: &str, value: String| {
        div()
            .flex_1()
            .p(px(14.0))
            .rounded(px(8.0))
            .bg(t.surface)
            .border_1()
            .border_color(t.border_subtle)
            .flex()
            .flex_col()
            .gap(px(4.0))
            .child(
                div()
                    .text_size(px(22.0))
                    .font_weight(FontWeight::BOLD)
                    .text_color(t.ac)
                    .child(SharedString::from(value)),
            )
            .child(
                div()
                    .text_size(px(12.0))
                    .text_color(t.tx3)
                    .child(SharedString::from(label.to_string())),
            )
    };

    let mut content = div()
        .id("insights_scroll")
        .flex_1()
        .min_h_0()
        .overflow_y_scroll()
        .p(px(20.0))
        .flex()
        .flex_col()
        .gap(px(18.0))
        .child(
            div()
                .flex()
                .gap(px(12.0))
                .child(metric(tr("Notas", "Notes"), s.note_count.to_string()))
                .child(metric(tr("Palabras", "Words"), s.total_words.to_string()))
                .child(metric(
                    tr("Promedio/nota", "Avg words"),
                    s.avg_words.to_string(),
                ))
                .child(metric(tr("Enlaces", "Links"), s.total_links.to_string()))
                .child(metric(
                    tr("Huérfanas", "Orphans"),
                    s.orphans.len().to_string(),
                )),
        );

    if !s.top_tags.is_empty() {
        let mut tags_wrap = div().flex().flex_wrap().gap(px(6.0));
        for (tag, count) in &s.top_tags {
            tags_wrap = tags_wrap.child(
                div()
                    .px(px(10.0))
                    .py(px(4.0))
                    .rounded(px(999.0))
                    .bg(t.panel)
                    .border_1()
                    .border_color(t.border_subtle)
                    .text_size(px(12.0))
                    .text_color(t.tx)
                    .child(SharedString::from(format!("#{tag} ({count})"))),
            );
        }
        content = content.child(
            div()
                .flex()
                .flex_col()
                .gap(px(8.0))
                .child(
                    div()
                        .text_size(px(13.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Etiquetas principales", "Top Tags")),
                )
                .child(tags_wrap),
        );
    }

    if !s.hubs.is_empty() {
        let mut hub_list = div().flex().flex_col().gap(px(4.0));
        for (idx, title, deg) in &s.hubs {
            let note_idx = *idx;
            hub_list =
                hub_list.child(
                    div()
                        .id(("ins_hub", note_idx))
                        .cursor_pointer()
                        .px(px(10.0))
                        .py(px(6.0))
                        .rounded(px(6.0))
                        .bg(t.surface)
                        .hover(|st| st.bg(t.hover))
                        .flex()
                        .justify_between()
                        .child(
                            div()
                                .text_size(px(13.0))
                                .text_color(t.tx)
                                .child(SharedString::from(title.clone())),
                        )
                        .child(div().text_size(px(12.0)).text_color(t.ac).child(
                            SharedString::from(format!("{deg} {}", tr("enlaces", "links"))),
                        ))
                        .on_mouse_down(
                            MouseButton::Left,
                            cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                                this.insights.close();
                                this.open_note_by_index(note_idx);
                                cx.notify();
                            }),
                        ),
                );
        }
        content = content.child(
            div()
                .flex()
                .flex_col()
                .gap(px(8.0))
                .child(
                    div()
                        .text_size(px(13.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Notas más conectadas", "Most Connected Notes")),
                )
                .child(hub_list),
        );
    }

    if !s.orphans.is_empty() {
        let mut orphan_list = div().flex().flex_wrap().gap(px(6.0));
        for (idx, title) in s.orphans.iter().take(24) {
            let note_idx = *idx;
            orphan_list = orphan_list.child(
                div()
                    .id(("ins_orphan", note_idx))
                    .cursor_pointer()
                    .px(px(10.0))
                    .py(px(5.0))
                    .rounded(px(6.0))
                    .bg(t.surface)
                    .border_1()
                    .border_color(t.border_subtle)
                    .hover(|st| st.bg(t.hover))
                    .text_size(px(12.0))
                    .text_color(t.tx2)
                    .child(SharedString::from(title.clone()))
                    .on_mouse_down(
                        MouseButton::Left,
                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                            this.insights.close();
                            this.open_note_by_index(note_idx);
                            cx.notify();
                        }),
                    ),
            );
        }
        content = content.child(
            div()
                .flex()
                .flex_col()
                .gap(px(8.0))
                .child(
                    div()
                        .text_size(px(13.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Notas huérfanas", "Orphan Notes")),
                )
                .child(orphan_list),
        );
    }

    if !s.broken_links.is_empty() {
        let mut broken_list = div().flex().flex_col().gap(px(4.0));
        for (bi, (idx, title, target)) in s.broken_links.iter().enumerate() {
            let note_idx = *idx;
            broken_list = broken_list.child(
                div()
                    .id(("ins_broken", bi))
                    .cursor_pointer()
                    .px(px(10.0))
                    .py(px(6.0))
                    .rounded(px(6.0))
                    .bg(t.surface)
                    .hover(|st| st.bg(t.hover))
                    .text_size(px(12.0))
                    .text_color(t.tx2)
                    .child(SharedString::from(format!("{title} → [[{target}]]")))
                    .on_mouse_down(
                        MouseButton::Left,
                        cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                            this.insights.close();
                            this.open_note_by_index(note_idx);
                            cx.notify();
                        }),
                    ),
            );
        }
        content = content.child(
            div()
                .flex()
                .flex_col()
                .gap(px(8.0))
                .child(
                    div()
                        .text_size(px(13.0))
                        .font_weight(FontWeight::SEMIBOLD)
                        .text_color(t.tx)
                        .child(tr("Enlaces rotos", "Broken Links")),
                )
                .child(broken_list),
        );
    }

    div()
        .id("insights_overlay")
        .absolute()
        .inset_0()
        .bg(t.canvas)
        .flex()
        .flex_col()
        .on_mouse_down(MouseButton::Left, |_, _, cx| cx.stop_propagation())
        .child(
            div()
                .flex()
                .items_center()
                .justify_between()
                .px(px(20.0))
                .py(px(14.0))
                .border_b_1()
                .border_color(t.border_subtle)
                .bg(t.panel)
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(px(10.0))
                        .child(icon("affiliate", 18.0, t.ac))
                        .child(
                            div()
                                .text_size(px(16.0))
                                .font_weight(FontWeight::SEMIBOLD)
                                .text_color(t.tx)
                                .child(tr("Estadísticas de la bóveda", "Vault Insights")),
                        ),
                )
                .child(button(
                    &t,
                    tr("Cerrar", "Close"),
                    ButtonKind::Ghost,
                    Some("x"),
                    cx.listener(|this, _, _, cx| {
                        this.insights.close();
                        cx.notify();
                    }),
                )),
        )
        .child(content)
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn computes_stats_orphans_and_broken_links() {
        let notes = vec![
            (
                "Alpha".into(),
                "hello [[Beta]] [[Missing]]".into(),
                vec!["work".into()],
            ),
            (
                "Beta".into(),
                "world note".into(),
                vec!["work".into(), "idea".into()],
            ),
            ("Alone".into(), "orphan text".into(), vec![]),
        ];
        let stats = compute_stats(&notes, extract_wikilinks);
        assert_eq!(stats.note_count, 3);
        assert_eq!(stats.total_links, 2);
        assert_eq!(stats.orphans.len(), 1);
        assert_eq!(stats.orphans[0].1, "Alone");
        assert_eq!(stats.broken_links.len(), 1);
        assert_eq!(stats.broken_links[0].2, "Missing");
        assert_eq!(stats.top_tags[0], ("work".into(), 2));
    }
}
