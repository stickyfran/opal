//! Internationalization (i18n) module for Opal based on Project Fluent.
//!
//! Provides compile-time embedded Fluent translations, zero-cost fallback,
//! runtime dynamic locale switching, and ergonomic `t!` macros.

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

use fluent_bundle::concurrent::FluentBundle;
use fluent_bundle::{FluentArgs, FluentResource};
use unic_langid::LanguageIdentifier;

pub const LOCALE_ES_ES: &str = "es-ES";
pub const LOCALE_EN_US: &str = "en-US";
pub const LOCALE_AUTO: &str = "auto";

const FTL_ES_ES: &str = include_str!("../resources/locales/es-ES/app.ftl");
const FTL_EN_US: &str = include_str!("../resources/locales/en-US/app.ftl");

/// Supported locales and their human-readable labels.
pub const SUPPORTED_LOCALES: [(&str, &str); 3] = [
    (LOCALE_AUTO, "Auto / Sistema"),
    (LOCALE_ES_ES, "Español"),
    (LOCALE_EN_US, "English"),
];

/// Global i18n manager.
pub struct I18nManager {
    configured_locale: RwLock<String>,
    current_locale: RwLock<String>,
    bundles: HashMap<String, FluentBundle<FluentResource>>,
}

impl I18nManager {
    pub fn new() -> Self {
        let mut bundles = HashMap::new();

        // 1. es-ES bundle
        let lang_es: LanguageIdentifier = LOCALE_ES_ES.parse().expect("valid es-ES langid");
        let mut bundle_es = FluentBundle::new_concurrent(vec![lang_es]);
        bundle_es.set_use_isolating(false);
        let res_es = FluentResource::try_new(FTL_ES_ES.to_string())
            .expect("Failed to parse embedded es-ES.ftl");
        bundle_es
            .add_resource(res_es)
            .expect("Failed to add es-ES resource");
        bundles.insert(LOCALE_ES_ES.to_string(), bundle_es);

        // 2. en-US bundle
        let lang_en: LanguageIdentifier = LOCALE_EN_US.parse().expect("valid en-US langid");
        let mut bundle_en = FluentBundle::new_concurrent(vec![lang_en]);
        bundle_en.set_use_isolating(false);
        let res_en = FluentResource::try_new(FTL_EN_US.to_string())
            .expect("Failed to parse embedded en-US.ftl");
        bundle_en
            .add_resource(res_en)
            .expect("Failed to add en-US resource");
        bundles.insert(LOCALE_EN_US.to_string(), bundle_en);

        Self {
            configured_locale: RwLock::new(LOCALE_AUTO.to_string()),
            current_locale: RwLock::new(LOCALE_EN_US.to_string()),
            bundles,
        }
    }

    /// Sets the current active locale. If "auto", inspects system locale.
    pub fn set_locale(&self, locale: &str) {
        let conf = if locale.is_empty() {
            LOCALE_AUTO
        } else {
            locale
        };
        let target = if conf == LOCALE_AUTO {
            detect_system_locale()
        } else if self.bundles.contains_key(conf) {
            conf.to_string()
        } else {
            LOCALE_EN_US.to_string()
        };

        if let Ok(mut lock) = self.configured_locale.write() {
            *lock = conf.to_string();
        }
        if let Ok(mut lock) = self.current_locale.write() {
            *lock = target;
        }
    }

    /// Gets user-configured locale string ("auto", "es-ES", "en-US").
    pub fn configured_locale(&self) -> String {
        self.configured_locale
            .read()
            .as_deref()
            .cloned()
            .unwrap_or_else(|_| LOCALE_AUTO.to_string())
    }

    /// Gets current effective locale string ("es-ES", "en-US").
    pub fn current_locale(&self) -> String {
        self.current_locale
            .read()
            .as_deref()
            .cloned()
            .unwrap_or_else(|_| LOCALE_EN_US.to_string())
    }

    /// Translates a message key with optional arguments.
    /// Falls back to en-US if translation is missing in the current locale.
    pub fn translate(&self, key: &str, args: Option<&FluentArgs>) -> String {
        let cur = self.current_locale();

        // Try current bundle
        if let Some(bundle) = self.bundles.get(&cur)
            && let Some(msg) = bundle.get_message(key)
            && let Some(pattern) = msg.value()
        {
            let mut errors = vec![];
            let val = bundle.format_pattern(pattern, args, &mut errors);
            return val.to_string();
        }

        // Fallback to en-US
        if cur != LOCALE_EN_US
            && let Some(bundle) = self.bundles.get(LOCALE_EN_US)
            && let Some(msg) = bundle.get_message(key)
            && let Some(pattern) = msg.value()
        {
            let mut errors = vec![];
            let val = bundle.format_pattern(pattern, args, &mut errors);
            return val.to_string();
        }

        // Ultimate fallback: key itself
        key.to_string()
    }
}

impl Default for I18nManager {
    fn default() -> Self {
        Self::new()
    }
}

/// Maps an environment locale value (e.g. `LANG` or `LC_ALL`) to a supported locale.
fn locale_from_env_value(val: &str) -> Option<&'static str> {
    let lower = val.trim().to_ascii_lowercase();
    if lower.starts_with("es") {
        Some(LOCALE_ES_ES)
    } else if lower.starts_with("en")
        || lower == "c"
        || lower.starts_with("c.")
        || lower == "posix"
        || lower.starts_with("posix.")
    {
        Some(LOCALE_EN_US)
    } else {
        None
    }
}

/// Detects the system language on Windows/macOS/Linux.
fn detect_system_locale() -> String {
    for var in &["LC_ALL", "LC_MESSAGES", "LANG"] {
        if let Ok(val) = std::env::var(var)
            && let Some(locale) = locale_from_env_value(&val)
        {
            return locale.to_string();
        }
    }

    LOCALE_EN_US.to_string()
}

static GLOBAL_I18N: OnceLock<I18nManager> = OnceLock::new();

pub fn manager() -> &'static I18nManager {
    GLOBAL_I18N.get_or_init(I18nManager::new)
}

pub fn set_locale(locale: &str) {
    manager().set_locale(locale);
}

pub fn configured_locale() -> String {
    manager().configured_locale()
}

pub fn current_locale() -> String {
    manager().current_locale()
}

pub fn translate(key: &str, args: Option<&FluentArgs>) -> String {
    manager().translate(key, args)
}

/// Inline bilingual helper for UI strings that are not yet moved into Fluent `.ftl` files.
/// Returns `es` when the active locale is Spanish (`es-ES`), otherwise `en`.
#[inline]
pub fn tr<'a>(es: &'a str, en: &'a str) -> &'a str {
    if current_locale() == LOCALE_ES_ES {
        es
    } else {
        en
    }
}

/// Owned version of [`tr`] for APIs expecting `String`.
#[inline]
pub fn trs(es: &str, en: &str) -> String {
    tr(es, en).to_string()
}

/// Shorthand macro for translation.
#[macro_export]
macro_rules! t {
    ($key:expr) => {
        $crate::i18n::translate($key, None)
    };
    ($key:expr, $($arg_name:ident = $arg_val:expr),* $(,)?) => {{
        let mut args = ::fluent_bundle::FluentArgs::new();
        $(
            args.set(stringify!($arg_name), $arg_val);
        )*
        $crate::i18n::translate($key, Some(&args))
    }};
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_i18n_translation() {
        let mgr = I18nManager::new();
        mgr.set_locale(LOCALE_ES_ES);
        assert_eq!(mgr.translate("sidebar-new-note", None), "Nueva nota");

        mgr.set_locale(LOCALE_EN_US);
        assert_eq!(mgr.translate("sidebar-new-note", None), "New Note");

        // Test arguments
        let mut args = FluentArgs::new();
        args.set("version", "1.0.0");
        assert_eq!(
            mgr.translate("update-available", Some(&args)),
            "New version available: v1.0.0"
        );

        // Fallback test
        assert_eq!(mgr.translate("non-existent-key", None), "non-existent-key");
    }

    #[test]
    fn test_locale_from_env_value() {
        assert_eq!(locale_from_env_value("es_AR.UTF-8"), Some(LOCALE_ES_ES));
        assert_eq!(locale_from_env_value("es-ES"), Some(LOCALE_ES_ES));
        assert_eq!(locale_from_env_value("en_US.UTF-8"), Some(LOCALE_EN_US));
        assert_eq!(locale_from_env_value("C"), Some(LOCALE_EN_US));
        assert_eq!(locale_from_env_value("C.UTF-8"), Some(LOCALE_EN_US));
        assert_eq!(locale_from_env_value("POSIX"), Some(LOCALE_EN_US));
        assert_eq!(locale_from_env_value("POSIX.UTF-8"), Some(LOCALE_EN_US));
        assert_eq!(locale_from_env_value(""), None);
        assert_eq!(locale_from_env_value("fr_FR.UTF-8"), None);
    }
}
