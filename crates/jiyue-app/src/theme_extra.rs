//! 11 Additional Noteriv Themes (16 total with Opal's 5 built-ins) + 8 Preset Accent Colors.

use crate::theme_tokens::SsotTokens;

pub const PRESET_ACCENTS: [(&str, u32); 8] = [
    ("Blue", 0x89B4FAFF),
    ("Lavender", 0xB4BEFEFF),
    ("Green", 0xA6E3A1FF),
    ("Teal", 0x94E2D5FF),
    ("Peach", 0xFAB387FF),
    ("Rose", 0xF38BA8FF),
    ("Yellow", 0xF9E2AFFF),
    ("Mauve", 0xCBA6F7FF),
];

pub const CATPPUCCIN_MOCHA: SsotTokens = SsotTokens {
    canvas: 0x11111BFF, panel: 0x181825FF, surface: 0x1E1E2EFF, elevated: 0x313244FF,
    hover: 0x313244FF, active: 0x45475AFF, selected: 0x89B4FA28, scrim: 0x00000099,
    border_subtle: 0x313244FF, border_default: 0x45475AFF, border_strong: 0x585B70FF, border_focus: 0x89B4FAFF,
    fg_primary: 0xCDD6F4FF, fg_secondary: 0xBAC2DEFF, fg_muted: 0x9399B2FF, fg_disabled: 0x6C7086FF,
    accent_default: 0x89B4FAFF, accent_hover: 0xB4BEFEFF, accent_soft: 0x89B4FA24, accent_on_accent: 0x11111BFF,
    status_ok: 0xA6E3A1FF, status_ok_soft: 0xA6E3A124, status_warn: 0xF9E2AFFF, status_warn_soft: 0xF9E2AF24,
    status_danger: 0xF38BA8FF, status_danger_soft: 0xF38BA824,
    syntax_keyword: 0xCBA6F7FF, syntax_string: 0xA6E3A1FF, syntax_function: 0x89B4FAFF, syntax_comment: 0x6C7086FF, syntax_type: 0xF9E2AFFF,
};

pub const NORD: SsotTokens = SsotTokens {
    canvas: 0x242933FF, panel: 0x292E39FF, surface: 0x2E3440FF, elevated: 0x3B4252FF,
    hover: 0x3B4252FF, active: 0x434C5EFF, selected: 0x88C0D028, scrim: 0x00000099,
    border_subtle: 0x3B4252FF, border_default: 0x434C5EFF, border_strong: 0x4C566AFF, border_focus: 0x88C0D0FF,
    fg_primary: 0xECEFF4FF, fg_secondary: 0xD8DEE9FF, fg_muted: 0x9AA5B8FF, fg_disabled: 0x616E88FF,
    accent_default: 0x88C0D0FF, accent_hover: 0x8FBCBBFF, accent_soft: 0x88C0D024, accent_on_accent: 0x242933FF,
    status_ok: 0xA3BE8CFF, status_ok_soft: 0xA3BE8C24, status_warn: 0xEBCB8BFF, status_warn_soft: 0xEBCB8B24,
    status_danger: 0xBF616AFF, status_danger_soft: 0xBF616A24,
    syntax_keyword: 0x81A1C1FF, syntax_string: 0xA3BE8CFF, syntax_function: 0x88C0D0FF, syntax_comment: 0x616E88FF, syntax_type: 0xEBCB8BFF,
};

pub const DRACULA: SsotTokens = SsotTokens {
    canvas: 0x1E1F29FF, panel: 0x21222CFF, surface: 0x282A36FF, elevated: 0x343746FF,
    hover: 0x383A4AFF, active: 0x44475AFF, selected: 0xBD93F928, scrim: 0x00000099,
    border_subtle: 0x343746FF, border_default: 0x44475AFF, border_strong: 0x6272A4FF, border_focus: 0xBD93F9FF,
    fg_primary: 0xF8F8F2FF, fg_secondary: 0xE2E2DCFF, fg_muted: 0x9CA3C4FF, fg_disabled: 0x6272A4FF,
    accent_default: 0xBD93F9FF, accent_hover: 0xFF79C6FF, accent_soft: 0xBD93F924, accent_on_accent: 0x1E1F29FF,
    status_ok: 0x50FA7BFF, status_ok_soft: 0x50FA7B24, status_warn: 0xF1FA8CFF, status_warn_soft: 0xF1FA8C24,
    status_danger: 0xFF5555FF, status_danger_soft: 0xFF555524,
    syntax_keyword: 0xFF79C6FF, syntax_string: 0xF1FA8CFF, syntax_function: 0x50FA7BFF, syntax_comment: 0x6272A4FF, syntax_type: 0x8BE9FDFF,
};

pub const GRUVBOX_DARK: SsotTokens = SsotTokens {
    canvas: 0x1D2021FF, panel: 0x242424FF, surface: 0x282828FF, elevated: 0x3C3836FF,
    hover: 0x3C3836FF, active: 0x504945FF, selected: 0xFE801928, scrim: 0x00000099,
    border_subtle: 0x3C3836FF, border_default: 0x504945FF, border_strong: 0x665C54FF, border_focus: 0xFE8019FF,
    fg_primary: 0xEBDBB2FF, fg_secondary: 0xD5C4A1FF, fg_muted: 0xA89984FF, fg_disabled: 0x7C6F64FF,
    accent_default: 0xFE8019FF, accent_hover: 0xFABD2FFF, accent_soft: 0xFE801924, accent_on_accent: 0x1D2021FF,
    status_ok: 0xB8BB26FF, status_ok_soft: 0xB8BB2624, status_warn: 0xFABD2FFF, status_warn_soft: 0xFABD2F24,
    status_danger: 0xFB4934FF, status_danger_soft: 0xFB493424,
    syntax_keyword: 0xFB4934FF, syntax_string: 0xB8BB26FF, syntax_function: 0x8EC07CFF, syntax_comment: 0x928374FF, syntax_type: 0xFABD2FFF,
};

pub const TOKYO_NIGHT: SsotTokens = SsotTokens {
    canvas: 0x16161EFF, panel: 0x1A1B26FF, surface: 0x1F2335FF, elevated: 0x292E42FF,
    hover: 0x292E42FF, active: 0x3B4261FF, selected: 0x7AA2F728, scrim: 0x00000099,
    border_subtle: 0x292E42FF, border_default: 0x3B4261FF, border_strong: 0x565F89FF, border_focus: 0x7AA2F7FF,
    fg_primary: 0xC0CAF5FF, fg_secondary: 0xA9B1D6FF, fg_muted: 0x787C99FF, fg_disabled: 0x565F89FF,
    accent_default: 0x7AA2F7FF, accent_hover: 0x7DCFFFFF, accent_soft: 0x7AA2F724, accent_on_accent: 0x16161EFF,
    status_ok: 0x9ECE6AFF, status_ok_soft: 0x9ECE6A24, status_warn: 0xE0AF68FF, status_warn_soft: 0xE0AF6824,
    status_danger: 0xF7768EFF, status_danger_soft: 0xF7768E24,
    syntax_keyword: 0xBB9AF7FF, syntax_string: 0x9ECE6AFF, syntax_function: 0x7AA2F7FF, syntax_comment: 0x565F89FF, syntax_type: 0x2AC3DEFF,
};

pub const SOLARIZED_DARK: SsotTokens = SsotTokens {
    canvas: 0x002028FF, panel: 0x00252EFF, surface: 0x002B36FF, elevated: 0x073642FF,
    hover: 0x073642FF, active: 0x124756FF, selected: 0x268BD228, scrim: 0x00000099,
    border_subtle: 0x073642FF, border_default: 0x1D4F5EFF, border_strong: 0x586E75FF, border_focus: 0x268BD2FF,
    fg_primary: 0xEEE8D5FF, fg_secondary: 0x93A1A1FF, fg_muted: 0x839496FF, fg_disabled: 0x586E75FF,
    accent_default: 0x268BD2FF, accent_hover: 0x2AA198FF, accent_soft: 0x268BD224, accent_on_accent: 0xFDF6E3FF,
    status_ok: 0x859900FF, status_ok_soft: 0x85990024, status_warn: 0xB58900FF, status_warn_soft: 0xB5890024,
    status_danger: 0xDC322FFF, status_danger_soft: 0xDC322F24,
    syntax_keyword: 0x859900FF, syntax_string: 0x2AA198FF, syntax_function: 0x268BD2FF, syntax_comment: 0x586E75FF, syntax_type: 0xB58900FF,
};

pub const ONE_DARK: SsotTokens = SsotTokens {
    canvas: 0x1F2329FF, panel: 0x21252BFF, surface: 0x282C34FF, elevated: 0x313640FF,
    hover: 0x313640FF, active: 0x3E4451FF, selected: 0x61AFEF28, scrim: 0x00000099,
    border_subtle: 0x313640FF, border_default: 0x3E4451FF, border_strong: 0x5C6370FF, border_focus: 0x61AFEFFF,
    fg_primary: 0xABB2BFFF, fg_secondary: 0x9DA5B4FF, fg_muted: 0x7F848EFF, fg_disabled: 0x5C6370FF,
    accent_default: 0x61AFEFFF, accent_hover: 0x56B6C2FF, accent_soft: 0x61AFEF24, accent_on_accent: 0x1F2329FF,
    status_ok: 0x98C379FF, status_ok_soft: 0x98C37924, status_warn: 0xE5C07BFF, status_warn_soft: 0xE5C07B24,
    status_danger: 0xE06C75FF, status_danger_soft: 0xE06C7524,
    syntax_keyword: 0xC678DDFF, syntax_string: 0x98C379FF, syntax_function: 0x61AFEFFF, syntax_comment: 0x5C6370FF, syntax_type: 0xE5C07BFF,
};

pub const GITHUB_DARK: SsotTokens = SsotTokens {
    canvas: 0x010409FF, panel: 0x090D13FF, surface: 0x0D1117FF, elevated: 0x161B22FF,
    hover: 0x1F242CFF, active: 0x30363DFF, selected: 0x58A6FF28, scrim: 0x00000099,
    border_subtle: 0x21262DFF, border_default: 0x30363DFF, border_strong: 0x484F58FF, border_focus: 0x58A6FFFF,
    fg_primary: 0xE6EDF3FF, fg_secondary: 0xC9D1D9FF, fg_muted: 0x8B949EFF, fg_disabled: 0x6E7681FF,
    accent_default: 0x58A6FFFF, accent_hover: 0x79C0FFFF, accent_soft: 0x58A6FF24, accent_on_accent: 0x0D1117FF,
    status_ok: 0x3FB950FF, status_ok_soft: 0x3FB95024, status_warn: 0xD29922FF, status_warn_soft: 0xD2992224,
    status_danger: 0xF85149FF, status_danger_soft: 0xF8514924,
    syntax_keyword: 0xFF7B72FF, syntax_string: 0xA5D6FFFF, syntax_function: 0xD2A8FFFF, syntax_comment: 0x8B949EFF, syntax_type: 0xFFA657FF,
};

pub const CATPPUCCIN_LATTE: SsotTokens = SsotTokens {
    canvas: 0xDCE0E8FF, panel: 0xE6E9EFFF, surface: 0xEFF1F5FF, elevated: 0xFFFFFFFF,
    hover: 0xDCE0E8FF, active: 0xCCD0DAFF, selected: 0x1E66F520, scrim: 0x00000055,
    border_subtle: 0xDCE0E8FF, border_default: 0xCCD0DAFF, border_strong: 0xBCC0CCFF, border_focus: 0x1E66F5FF,
    fg_primary: 0x4C4F69FF, fg_secondary: 0x5C5F77FF, fg_muted: 0x6C6F85FF, fg_disabled: 0x9CA0B0FF,
    accent_default: 0x1E66F5FF, accent_hover: 0x7287FDFF, accent_soft: 0x1E66F518, accent_on_accent: 0xFFFFFFFF,
    status_ok: 0x40A02BFF, status_ok_soft: 0x40A02B18, status_warn: 0xDF8E1DFF, status_warn_soft: 0xDF8E1D18,
    status_danger: 0xD20F39FF, status_danger_soft: 0xD20F3918,
    syntax_keyword: 0x8839EFFF, syntax_string: 0x40A02BFF, syntax_function: 0x1E66F5FF, syntax_comment: 0x8C8FA1FF, syntax_type: 0xDF8E1DFF,
};

pub const SOLARIZED_LIGHT: SsotTokens = SsotTokens {
    canvas: 0xEEE8D5FF, panel: 0xF5EFE0FF, surface: 0xFDF6E3FF, elevated: 0xFFFDF5FF,
    hover: 0xE6DFCCFF, active: 0xDDD6C1FF, selected: 0x268BD220, scrim: 0x00000055,
    border_subtle: 0xE6DFCCFF, border_default: 0xD3CBB8FF, border_strong: 0x93A1A1FF, border_focus: 0x268BD2FF,
    fg_primary: 0x073642FF, fg_secondary: 0x586E75FF, fg_muted: 0x657B83FF, fg_disabled: 0x93A1A1FF,
    accent_default: 0x268BD2FF, accent_hover: 0x2AA198FF, accent_soft: 0x268BD218, accent_on_accent: 0xFDF6E3FF,
    status_ok: 0x859900FF, status_ok_soft: 0x85990018, status_warn: 0xB58900FF, status_warn_soft: 0xB5890018,
    status_danger: 0xDC322FFF, status_danger_soft: 0xDC322F18,
    syntax_keyword: 0x859900FF, syntax_string: 0x2AA198FF, syntax_function: 0x268BD2FF, syntax_comment: 0x93A1A1FF, syntax_type: 0xB58900FF,
};

pub const GITHUB_LIGHT: SsotTokens = SsotTokens {
    canvas: 0xEAEEF2FF, panel: 0xF6F8FAFF, surface: 0xFFFFFFFF, elevated: 0xF6F8FAFF,
    hover: 0xEAEEF2FF, active: 0xD8DEE4FF, selected: 0x0969DA20, scrim: 0x00000055,
    border_subtle: 0xE5E9F0FF, border_default: 0xD0D7DEFF, border_strong: 0x8C959FFF, border_focus: 0x0969DAFF,
    fg_primary: 0x1F2328FF, fg_secondary: 0x424A53FF, fg_muted: 0x656D76FF, fg_disabled: 0x8C959FFF,
    accent_default: 0x0969DAFF, accent_hover: 0x0550AEFF, accent_soft: 0x0969DA18, accent_on_accent: 0xFFFFFFFF,
    status_ok: 0x1A7F37FF, status_ok_soft: 0x1A7F3718, status_warn: 0x9A6700FF, status_warn_soft: 0x9A670018,
    status_danger: 0xCF222EFF, status_danger_soft: 0xCF222E18,
    syntax_keyword: 0xCF222EFF, syntax_string: 0x0A3069FF, syntax_function: 0x8250DFFF, syntax_comment: 0x6E7781FF, syntax_type: 0x953800FF,
};
