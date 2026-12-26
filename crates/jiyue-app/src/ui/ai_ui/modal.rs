//! Dialogs of the AI features: consent before the first use, the rewrite instruction, the summary
//! confirmation, and the confirmation before a provider is removed.

use gpui::{AnyElement, App, Context, MouseDownEvent, Window, div, prelude::*, px};

use super::{Modal, effective_config, host_of, notes, selection, settings};
use crate::RustdianApp;
use crate::ui::widgets::{ButtonKind, button, modal};

/// A close handler for a dialog (fresh copy for each use).
fn closer(
    cx: &mut Context<RustdianApp>,
) -> impl Fn(&MouseDownEvent, &mut Window, &mut App) + 'static {
    cx.listener(|this, _: &MouseDownEvent, _, cx| {
        this.ext.ai.modal = Modal::None;
        this.ext.ai.target = None;
        cx.notify();
    })
}

fn paragraph(text: &str) -> gpui::Div {
    div().pb(px(8.0)).child(text.to_string())
}

/// Renders the open dialog. Called only while `modal` is not `Modal::None`.
pub fn render(app: &RustdianApp, cx: &mut Context<RustdianApp>) -> AnyElement {
    let t = app.theme;
    match &app.ext.ai.modal {
        Modal::None => div().into_any_element(),
        Modal::Consent => {
            // The provider that would be used once AI is on (the master switch is still off here).
            let cfg = effective_config(&app.ext.ai);
            let who = match cfg
                .active_chat
                .as_deref()
                .and_then(|id| cfg.providers.iter().find(|p| p.id == id))
            {
                Some(p) => format!("{}（{}）", p.name, host_of(&p.base_url)),
                None => crate::i18n::tr("Sin proveedor seleccionado", "No provider selected")
                    .to_string(),
            };
            let body = div()
                .flex()
                .flex_col()
                .text_color(t.tx2)
                .child(paragraph(&format!(
                    "When enabled, AI sends selected content to your configured provider: {who}."
                )))
                .child(paragraph(crate::i18n::tr("· Chat: se muestra vista previa antes de enviar.", "· Chat: preview is shown before sending.")))
                .child(paragraph(crate::i18n::tr("· Selección y resúmenes: el texto elegido o la nota.", "· Selection & summary: selected text or full note.")))
                .child(paragraph(
                    crate::i18n::tr("· Índice vectorial: notas no excluidas enviadas al servicio de embeddings.", "· Vector index: non-excluded notes sent to embedding provider."),
                ))
                .child(paragraph(
                    crate::i18n::tr("Las carpetas y etiquetas excluidas nunca se envían. Las claves se guardan en credentials.toml.", "Excluded folders/tags are never sent. API keys are stored in credentials.toml."),
                ));
            let footer = vec![
                button(
                    &t,
                    crate::i18n::tr("Cancelar", "Cancel"),
                    ButtonKind::Secondary,
                    None,
                    closer(cx),
                )
                .into_any_element(),
                button(
                    &t,
                    crate::i18n::tr("Entendido, activar", "I Understand, Enable"),
                    ButtonKind::Primary,
                    None,
                    cx.listener(|this, _: &MouseDownEvent, _, cx| {
                        settings::confirm_enable(this, cx);
                    }),
                )
                .into_any_element(),
            ];
            modal(
                &t,
                crate::i18n::tr("Activar IA", "Enable AI"),
                body,
                footer,
                480.0,
                closer(cx),
            )
        }
        Modal::Rewrite => {
            let body = div()
                .flex()
                .flex_col()
                .gap(px(10.0))
                .child(div().text_color(t.tx2).child(crate::i18n::tr(
                    "Escribe cómo quieres reescribir la selección. Verás un diff antes de aplicar.",
                    "Enter rewrite instructions. A diff is shown before replacing.",
                )))
                .child(
                    div()
                        .w(px(436.0))
                        .h(px(32.0))
                        .children(app.ext.ai.inputs.rewrite.clone()),
                );
            let footer = vec![
                button(
                    &t,
                    crate::i18n::tr("Cancelar", "Cancel"),
                    ButtonKind::Secondary,
                    None,
                    closer(cx),
                )
                .into_any_element(),
                button(
                    &t,
                    crate::i18n::tr("Reescribir", "Rewrite"),
                    ButtonKind::Primary,
                    Some("pencil"),
                    cx.listener(|this, _: &MouseDownEvent, _, cx| {
                        selection::confirm_rewrite_from_modal(this, cx);
                    }),
                )
                .into_any_element(),
            ];
            modal(
                &t,
                crate::i18n::tr("Reescribir selección", "Rewrite Selection"),
                body,
                footer,
                480.0,
                closer(cx),
            )
        }
        Modal::Summary => {
            let (provider, target_len) = {
                let cfg = effective_config(&app.ext.ai);
                let provider = cfg
                    .chat_provider()
                    .map(|p| format!("{}（{}）", p.name, host_of(&p.base_url)))
                    .unwrap_or_else(|| {
                        crate::i18n::tr("Sin proveedor configurado", "No provider configured")
                            .into()
                    });
                let len = app
                    .ext
                    .ai
                    .target
                    .as_ref()
                    .map(|t| t.text.chars().count())
                    .unwrap_or(0);
                (provider, len)
            };
            let body = div()
                .flex()
                .flex_col()
                .text_color(t.tx2)
                .child(paragraph(&format!(
                    "Send full note (~{target_len} chars) to {provider} for summary."
                )))
                .child(paragraph(crate::i18n::tr(
                    "El resumen aparecerá en el panel de IA para insertarlo si quieres.",
                    "Summary appears in the AI panel and can be inserted at the top.",
                )));
            let footer = vec![
                button(
                    &t,
                    crate::i18n::tr("Cancelar", "Cancel"),
                    ButtonKind::Secondary,
                    None,
                    closer(cx),
                )
                .into_any_element(),
                button(
                    &t,
                    crate::i18n::tr("Enviar y resumir", "Send & Summarize"),
                    ButtonKind::Primary,
                    Some("file-text"),
                    cx.listener(|this, _: &MouseDownEvent, _, cx| {
                        notes::confirm_summary(this, cx);
                    }),
                )
                .into_any_element(),
            ];
            modal(
                &t,
                crate::i18n::tr("Resumir nota actual", "Summarize Note"),
                body,
                footer,
                460.0,
                closer(cx),
            )
        }
        Modal::DeleteProvider(id) => {
            let name = app
                .ext
                .ai
                .config
                .providers
                .iter()
                .find(|p| &p.id == id)
                .map(|p| p.name.clone())
                .unwrap_or_default();
            let body = div()
                .flex()
                .flex_col()
                .text_color(t.tx2)
                .child(paragraph(&format!("Delete provider «{name}»?")))
                .child(paragraph(crate::i18n::tr(
                    "Su clave API también se borrará de credentials.toml.",
                    "Its saved API key will also be removed from credentials.toml.",
                )));
            let id = id.clone();
            let footer = vec![
                button(
                    &t,
                    crate::i18n::tr("Cancelar", "Cancel"),
                    ButtonKind::Secondary,
                    None,
                    closer(cx),
                )
                .into_any_element(),
                button(
                    &t,
                    crate::i18n::tr("Eliminar", "Delete"),
                    ButtonKind::Danger,
                    None,
                    cx.listener(move |this, _: &MouseDownEvent, _, cx| {
                        settings::delete_provider(this, &id, cx);
                    }),
                )
                .into_any_element(),
            ];
            modal(
                &t,
                crate::i18n::tr("Eliminar proveedor", "Delete Provider"),
                body,
                footer,
                420.0,
                closer(cx),
            )
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_dialog_is_none() {
        assert_eq!(Modal::default(), Modal::None);
    }
}
