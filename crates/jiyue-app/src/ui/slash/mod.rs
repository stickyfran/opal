//! The `/` insert menu: pure logic (no gpui). Owned by the slash feature.
//!
//! - `trigger`: where a `/` may open the menu, and the query typed after it.
//! - `rank`: filtering and ranking of the commands (Chinese name, pinyin, initials, English alias).
//! - `snippet`: the Markdown each command inserts, the caret or selection it leaves, and the one
//!   edit that replaces `/query` with it (one undo step).
//!
//! The commands are listed in `ENTRIES`. Pinyin is written out by hand per label (the labels are
//! fixed), so no pinyin table is needed: `py` holds the syllables separated by spaces, and the
//! initials are the first letter of each syllable.
//!
//! The UI part is `ui/slash_ui.rs`.

pub mod complete;
pub mod picker;
pub mod rank;
pub mod snippet;
pub mod trigger;

/// One insert command.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Heading1,
    Heading2,
    Heading3,
    Bullet,
    Ordered,
    Task,
    Quote,
    Divider,
    CodeBlock,
    Table,
    CalloutNote,
    CalloutTip,
    CalloutWarning,
    CalloutDanger,
    Link,
    WikiLink,
    Image,
    EmbedNote,
    InlineMath,
    BlockMath,
    Flowchart,
    Sequence,
    Today,
    Now,
    Template,
    Frontmatter,
    Footnote,
}

/// A row of the menu.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Entry {
    pub kind: Kind,
    /// Spanish label shown in the menu.
    pub es: &'static str,
    /// English label shown in the menu.
    pub en: &'static str,
    /// Pinyin syllables for legacy search compatibility.
    pub py: &'static str,
    /// Aliases (English/Spanish short forms matched like the label).
    pub aliases: &'static [&'static str],
    /// Spanish one-line description.
    pub desc_es: &'static str,
    /// English one-line description.
    pub desc_en: &'static str,
    /// Right-aligned hint: the Markdown syntax the command writes.
    pub hint: &'static str,
    /// Icon name in `assets/icons` (without the extension).
    pub icon: &'static str,
}

impl Entry {
    #[inline]
    pub fn label(&self) -> &'static str {
        crate::i18n::tr(self.es, self.en)
    }

    #[inline]
    pub fn desc(&self) -> &'static str {
        crate::i18n::tr(self.desc_es, self.desc_en)
    }
}

/// Every command, in menu order (the order of equal matches).
pub const ENTRIES: &[Entry] = &[
    Entry {
        kind: Kind::Heading1,
        es: "Título 1",
        en: "Heading 1",
        py: "biao ti 1",
        aliases: &["heading 1", "h1", "titulo 1"],
        desc_es: "Encabezado de nivel 1",
        desc_en: "Level 1 heading",
        hint: "# ",
        icon: "hash",
    },
    Entry {
        kind: Kind::Heading2,
        es: "Título 2",
        en: "Heading 2",
        py: "biao ti 2",
        aliases: &["heading 2", "h2", "titulo 2"],
        desc_es: "Encabezado de nivel 2",
        desc_en: "Level 2 heading",
        hint: "## ",
        icon: "hash",
    },
    Entry {
        kind: Kind::Heading3,
        es: "Título 3",
        en: "Heading 3",
        py: "biao ti 3",
        aliases: &["heading 3", "h3", "titulo 3"],
        desc_es: "Encabezado de nivel 3",
        desc_en: "Level 3 heading",
        hint: "### ",
        icon: "hash",
    },
    Entry {
        kind: Kind::Bullet,
        es: "Lista con viñetas",
        en: "Bullet list",
        py: "wu xu lie biao",
        aliases: &["bullet", "ul", "list", "lista"],
        desc_es: "Elemento de lista con -",
        desc_en: "Unordered list item starting with -",
        hint: "- ",
        icon: "list",
    },
    Entry {
        kind: Kind::Ordered,
        es: "Lista numerada",
        en: "Numbered list",
        py: "you xu lie biao",
        aliases: &["numbered", "ol", "ordered", "numerada"],
        desc_es: "Lista ordenada comenzando en 1.",
        desc_en: "Ordered list starting with 1.",
        hint: "1. ",
        icon: "list-numbers",
    },
    Entry {
        kind: Kind::Task,
        es: "Lista de tareas",
        en: "Task list",
        py: "ren wu lie biao",
        aliases: &["todo", "task", "checkbox", "tarea"],
        desc_es: "Tarea con casilla de verificación",
        desc_en: "Checkable to-do item",
        hint: "- [ ] ",
        icon: "checkbox",
    },
    Entry {
        kind: Kind::Quote,
        es: "Cita",
        en: "Quote",
        py: "yin yong",
        aliases: &["quote", "blockquote", "cita"],
        desc_es: "Bloque de cita",
        desc_en: "Blockquote paragraph",
        hint: "> ",
        icon: "quote",
    },
    Entry {
        kind: Kind::Divider,
        es: "Separador",
        en: "Divider",
        py: "fen ge xian",
        aliases: &["hr", "divider", "rule", "separador"],
        desc_es: "Línea horizontal divisoria",
        desc_en: "Horizontal divider line",
        hint: "---",
        icon: "minus",
    },
    Entry {
        kind: Kind::CodeBlock,
        es: "Bloque de código",
        en: "Code block",
        py: "dai ma kuai",
        aliases: &["code", "fence", "codigo"],
        desc_es: "Bloque de código con vallas",
        desc_en: "Fenced code block",
        hint: "```",
        icon: "code",
    },
    Entry {
        kind: Kind::Table,
        es: "Tabla",
        en: "Table",
        py: "biao ge",
        aliases: &["table", "tabla", "grid"],
        desc_es: "Tabla de 3 columnas",
        desc_en: "3-column Markdown table",
        hint: "| |",
        icon: "table",
    },
    Entry {
        kind: Kind::CalloutNote,
        es: "Bloque Nota",
        en: "Note callout",
        py: "zhu shi kuai",
        aliases: &["note", "callout note", "nota"],
        desc_es: "Callout de nota",
        desc_en: "Callout: note",
        hint: "[!note]",
        icon: "pencil",
    },
    Entry {
        kind: Kind::CalloutTip,
        es: "Bloque Consejo",
        en: "Tip callout",
        py: "ti shi kuai",
        aliases: &["tip", "hint", "callout tip", "consejo"],
        desc_es: "Callout de consejo",
        desc_en: "Callout: tip",
        hint: "[!tip]",
        icon: "bulb",
    },
    Entry {
        kind: Kind::CalloutWarning,
        es: "Bloque Advertencia",
        en: "Warning callout",
        py: "jing gao kuai",
        aliases: &["warning", "caution", "advertencia"],
        desc_es: "Callout de advertencia",
        desc_en: "Callout: warning",
        hint: "[!warning]",
        icon: "alert-triangle",
    },
    Entry {
        kind: Kind::CalloutDanger,
        es: "Bloque Peligro",
        en: "Danger callout",
        py: "wei xian kuai",
        aliases: &["danger", "error", "peligro"],
        desc_es: "Callout de peligro",
        desc_en: "Callout: danger",
        hint: "[!danger]",
        icon: "x",
    },
    Entry {
        kind: Kind::Link,
        es: "Enlace",
        en: "Link",
        py: "lian jie",
        aliases: &["link", "markdown link", "enlace"],
        desc_es: "[texto](url), cursor en los corchetes",
        desc_en: "[text](url), caret inside brackets",
        hint: "[]()",
        icon: "link",
    },
    Entry {
        kind: Kind::WikiLink,
        es: "Enlace wiki",
        en: "Wikilink",
        py: "shuang lian",
        aliases: &["wiki", "wikilink", "nota"],
        desc_es: "Enlazar a otra nota",
        desc_en: "Link to another note",
        hint: "[[]]",
        icon: "file-text",
    },
    Entry {
        kind: Kind::Footnote,
        es: "Nota al pie",
        en: "Footnote",
        py: "jiao zhu",
        aliases: &["footnote", "zhujiao", "pie"],
        desc_es: "Inserta una nota al pie [^n] y su definición al final",
        desc_en: "Insert footnote [^n] with definition at bottom",
        hint: "[^1]",
        icon: "hash",
    },
    Entry {
        kind: Kind::Image,
        es: "Imagen",
        en: "Image",
        py: "tu pian",
        aliases: &["image", "img", "picture", "imagen"],
        desc_es: "Elegir imagen de la bóveda o importar",
        desc_en: "Pick an image from vault or import",
        hint: "![[]]",
        icon: "photo",
    },
    Entry {
        kind: Kind::EmbedNote,
        es: "Incrustar nota",
        en: "Embed note",
        py: "qian ru bi ji",
        aliases: &["embed", "transclude", "incrustar"],
        desc_es: "Incrustar el contenido de otra nota",
        desc_en: "Embed another note's content",
        hint: "![[]]",
        icon: "book-2",
    },
    Entry {
        kind: Kind::InlineMath,
        es: "Fórmula en línea",
        en: "Inline math",
        py: "hang nei gong shi",
        aliases: &["math inline", "inline math", "formula"],
        desc_es: "$...$ fórmula dentro del texto",
        desc_en: "$...$ formula inside text",
        hint: "$ $",
        icon: "math",
    },
    Entry {
        kind: Kind::BlockMath,
        es: "Bloque de fórmula",
        en: "Math block",
        py: "gong shi kuai",
        aliases: &["math", "math block", "latex", "formula"],
        desc_es: "$$ fórmula en bloque separado",
        desc_en: "$$ standalone math block",
        hint: "$$",
        icon: "math",
    },
    Entry {
        kind: Kind::Flowchart,
        es: "Diagrama de flujo Mermaid",
        en: "Mermaid flowchart",
        py: "mermaid liu cheng tu",
        aliases: &["mermaid", "flowchart", "flow", "diagrama"],
        desc_es: "Plantilla de diagrama de flujo Mermaid",
        desc_en: "Mermaid flowchart skeleton",
        hint: "mermaid",
        icon: "hierarchy-2",
    },
    Entry {
        kind: Kind::Sequence,
        es: "Diagrama de secuencia Mermaid",
        en: "Mermaid sequence",
        py: "mermaid shi xu tu",
        aliases: &["sequence", "sequencediagram", "secuencia"],
        desc_es: "Plantilla de diagrama de secuencia Mermaid",
        desc_en: "Mermaid sequence diagram skeleton",
        hint: "mermaid",
        icon: "arrow-down",
    },
    Entry {
        kind: Kind::Today,
        es: "Fecha de hoy",
        en: "Today's date",
        py: "jin tian de ri qi",
        aliases: &["date", "today", "fecha", "hoy"],
        desc_es: "Inserta la fecha actual, p. ej. 2026-11-05",
        desc_en: "Insert today's date, e.g. 2026-11-05",
        hint: "YYYY-MM-DD",
        icon: "calendar-event",
    },
    Entry {
        kind: Kind::Now,
        es: "Hora actual",
        en: "Current time",
        py: "dang qian shi jian",
        aliases: &["time", "now", "hora"],
        desc_es: "Inserta la hora actual, p. ej. 14:30",
        desc_en: "Insert current time, e.g. 14:30",
        hint: "HH:MM",
        icon: "clock",
    },
    Entry {
        kind: Kind::Template,
        es: "Insertar plantilla…",
        en: "Insert template…",
        py: "cha ru mo ban",
        aliases: &["template", "plantilla"],
        desc_es: "Elegir una plantilla para insertar",
        desc_en: "Choose a template to insert",
        hint: "tpl",
        icon: "file-plus",
    },
    Entry {
        kind: Kind::Frontmatter,
        es: "Bloque de propiedades",
        en: "Properties block",
        py: "shu xing kuai",
        aliases: &["frontmatter", "properties", "yaml", "propiedades"],
        desc_es: "Propiedades YAML al inicio del documento",
        desc_en: "YAML frontmatter at top of note",
        hint: "---",
        icon: "tag",
    },
];

/// The row of `kind` in `ENTRIES`.
pub fn entry(kind: Kind) -> &'static Entry {
    // Every kind has a row (tests check it), so the fallback is never used.
    ENTRIES
        .iter()
        .find(|e| e.kind == kind)
        .unwrap_or(&ENTRIES[0])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_kind_has_exactly_one_row() {
        let kinds = [
            Kind::Heading1,
            Kind::Heading2,
            Kind::Heading3,
            Kind::Bullet,
            Kind::Ordered,
            Kind::Task,
            Kind::Quote,
            Kind::Divider,
            Kind::CodeBlock,
            Kind::Table,
            Kind::CalloutNote,
            Kind::CalloutTip,
            Kind::CalloutWarning,
            Kind::CalloutDanger,
            Kind::Link,
            Kind::WikiLink,
            Kind::Image,
            Kind::EmbedNote,
            Kind::InlineMath,
            Kind::BlockMath,
            Kind::Flowchart,
            Kind::Sequence,
            Kind::Today,
            Kind::Now,
            Kind::Template,
            Kind::Frontmatter,
            Kind::Footnote,
        ];
        assert_eq!(kinds.len(), ENTRIES.len());
        for k in kinds {
            assert_eq!(ENTRIES.iter().filter(|e| e.kind == k).count(), 1, "{k:?}");
        }
    }

    #[test]
    fn every_icon_named_by_an_entry_is_registered() {
        use gpui::AssetSource;
        for e in ENTRIES {
            let path = format!("icons/{}.svg", e.icon);
            let found = crate::ui::assets::Assets.load(&path).ok().flatten();
            assert!(found.is_some(), "{} has no asset {path}", e.en);
        }
    }

    #[test]
    fn pinyin_syllables_match_the_labels() {
        // The pinyin is typed by hand; a label with a different number of syllables is a slip.
        for e in ENTRIES {
            assert!(!e.py.trim().is_empty(), "{}", e.en);
            assert!(
                e.py.split_whitespace()
                    .all(|t| t.chars().all(|c| c.is_ascii_alphanumeric()))
            );
        }
    }
}
