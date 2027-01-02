from __future__ import annotations


SYSTEM_CSS = b"""
window { background-color: @theme_bg_color; color: @theme_fg_color; }
headerbar { box-shadow: none; }
.sidebar { background-color: shade(@theme_bg_color, 0.88); padding: 18px; border-right: 1px solid @borders; }
.sidebar list { background-color: transparent; }
.sidebar row { border-radius: 6px; margin: 2px 0; }
.sidebar row:selected { background-color: @theme_selected_bg_color; color: @theme_selected_fg_color; }
.brand { font-size: 22px; font-weight: bold; }
.muted-light { opacity: 0.70; }
.server-title { font-size: 24px; font-weight: bold; }
.eyebrow { font-size: 10px; font-weight: bold; letter-spacing: 1.2px; opacity: 0.72; }
.content-pad { padding: 18px; }
.profile-card { background-color: @theme_base_color; border: 1px solid @borders; border-radius: 8px; padding: 22px; }
.tool-strip { background-color: shade(@theme_bg_color, 0.96); border-bottom: 1px solid @borders; padding: 8px; }
.transfer-panel { background-color: shade(@theme_bg_color, 0.96); border-bottom: 1px solid @borders; padding: 8px 12px; }
.transfer-panel progressbar trough, .transfer-panel progressbar progress { min-height: 8px; }
.session-strip { background-color: shade(@theme_bg_color, 0.92); border-bottom: 1px solid @borders; padding: 8px; }
.empty-state { opacity: 0.68; font-size: 16px; }
.file-panel { background-color: @theme_base_color; padding: 12px; }
.statusbar { background-color: shade(@theme_bg_color, 0.88); border-top: 1px solid @borders; padding: 7px 12px; }
button.suggested-action { background-image: none; background-color: @theme_selected_bg_color; border-color: @theme_selected_bg_color; color: @theme_selected_fg_color; }
button.destructive-action { background-image: none; background-color: #c72e3b; border-color: #c72e3b; color: white; }
"""


VSCODE_DARK_CSS = b"""
window, .background { background-color: #111a28; color: #cfdae9; }
headerbar {
  background-image: none;
  background-color: #101722;
  color: #f0f0f0;
  border-bottom: 1px solid #263549;
  box-shadow: none;
}
headerbar button {
  background-image: none;
  background-color: transparent;
  color: #cfdae9;
  border-color: transparent;
}
headerbar button:hover { background-color: #2a2d2e; color: white; }
.sidebar {
  background-color: #101722;
  color: #cfdae9;
  padding: 18px;
  border-right: 1px solid #263549;
}
.sidebar list { background-color: transparent; color: #cfdae9; }
.sidebar row { border-radius: 6px; margin: 2px 0; }
.sidebar row:hover { background-color: #2a2d2e; }
.sidebar row:selected { background-color: #204462; color: white; }
.sidebar entry {
  background-image: none;
  background-color: #192333;
  color: #f0f0f0;
  border: 1px solid #344359;
}
.sidebar entry:focus { border-color: #2385cf; }
.brand { font-size: 22px; font-weight: bold; color: #f0f0f0; }
.muted-light { color: #a6b7cd; }
.server-title { font-size: 24px; font-weight: bold; color: #f0f0f0; }
.eyebrow { font-size: 10px; font-weight: bold; letter-spacing: 1.2px; color: #a6b7cd; }
.content-pad { padding: 18px; }
.profile-card {
  background-color: #192333;
  border: 1px solid #344359;
  border-radius: 8px;
  padding: 22px;
}
.tool-strip { background-color: #192333; border-bottom: 1px solid #344359; padding: 8px; }
.transfer-panel { background-color: #192333; border-bottom: 1px solid #344359; padding: 8px 12px; }
.transfer-panel progressbar trough, .transfer-panel progressbar progress { min-height: 8px; }
.session-strip { background-color: #101722; border-bottom: 1px solid #344359; padding: 8px; }
.empty-state { color: #a6b7cd; font-size: 16px; }
.file-panel { background-color: #111a28; padding: 12px; }
.statusbar { background-color: #152437; color: #add8ff; border-top: 1px solid #344359; padding: 7px 12px; }
entry, textview text {
  background-color: #111a28;
  color: #e4ecf8;
  border-color: #344359;
}
entry:focus { border-color: #2385cf; }
textview { border: 1px solid #344359; }
button {
  background-image: none;
  background-color: #243348;
  color: #e5e5e5;
  border-color: #4a4a4a;
}
button:hover { background-color: #3e3e42; border-color: #5a5a5a; }
button:disabled { color: #777777; background-color: #2a2a2a; }
button.suggested-action {
  background-image: none;
  background-color: #1169a6;
  border-color: #1169a6;
  color: white;
}
button.suggested-action:hover { background-color: #1177bb; }
button.destructive-action {
  background-image: none;
  background-color: #a1260d;
  border-color: #a1260d;
  color: white;
}
notebook, notebook > stack { background: #111a28; }
notebook > header { background-color: #101722; border-color: #263549; }
notebook > header tab { color: #a6b7cd; border: 0; padding: 7px 14px; }
notebook > header tab:hover { background: #20314a; color: white; }
notebook > header tab:checked { background: #233550; color: white; box-shadow: inset 0 -2px #2385cf; }
treeview.view { background-color: #111a28; color: #cfdae9; }
treeview.view:selected { background-color: #094771; color: white; }
treeview header button { background-color: #192333; border-color: #344359; color: #cfdae9; }
scrollbar trough { background-color: #111a28; }
scrollbar slider { background-color: #4f4f4f; min-width: 10px; min-height: 10px; }
separator { background-color: #344359; }
"""


LIGHT_CSS = b"""
window, .background { background-color: #f3f3f3; color: #242424; }
headerbar {
  background-image: none;
  background-color: #ffffff;
  color: #242424;
  border-bottom: 1px solid #e4ecf8;
  box-shadow: none;
}
.sidebar { background-color: #f7f7f7; color: #242424; padding: 18px; border-right: 1px solid #e4ecf8; }
.sidebar list { background-color: transparent; color: #242424; }
.sidebar row { border-radius: 6px; margin: 2px 0; }
.sidebar row:hover { background-color: #e8e8e8; }
.sidebar row:selected { background-color: #e4e6f1; color: #242424; }
.brand { font-size: 22px; font-weight: bold; color: #1f1f1f; }
.muted-light { color: #616161; }
.server-title { font-size: 24px; font-weight: bold; color: #1f1f1f; }
.eyebrow { font-size: 10px; font-weight: bold; letter-spacing: 1.2px; color: #616161; }
.content-pad { padding: 18px; }
.profile-card { background-color: white; border: 1px solid #e4ecf8; border-radius: 8px; padding: 22px; }
.tool-strip { background-color: #f3f3f3; border-bottom: 1px solid #e4ecf8; padding: 8px; }
.transfer-panel { background-color: #f3f3f3; border-bottom: 1px solid #e4ecf8; padding: 8px 12px; }
.transfer-panel progressbar trough, .transfer-panel progressbar progress { min-height: 8px; }
.session-strip { background-color: #ffffff; border-bottom: 1px solid #e4ecf8; padding: 8px; }
.empty-state { color: #616161; font-size: 16px; }
.file-panel { background-color: white; padding: 12px; }
.statusbar { background-color: #152437; color: #add8ff; border-top: 1px solid #344359; padding: 7px 12px; }
entry, textview text { background-color: white; color: #242424; border-color: #cecece; }
entry:focus { border-color: #2385cf; }
textview { border: 1px solid #cecece; }
button { background-image: none; background-color: #ffffff; color: #242424; border-color: #c8c8c8; }
button:hover { background-color: #e8e8e8; }
button.suggested-action { background-image: none; background-color: #1169a6; border-color: #1169a6; color: white; }
button.suggested-action:hover { background-color: #1177bb; }
button.destructive-action { background-image: none; background-color: #c72e3b; border-color: #c72e3b; color: white; }
notebook > header { background-color: #f3f3f3; border-color: #e4ecf8; }
notebook > header tab { color: #616161; border: 0; padding: 7px 14px; }
notebook > header tab:checked { background: white; color: #242424; box-shadow: inset 0 -2px #2385cf; }
treeview.view { background-color: white; color: #242424; }
treeview.view:selected { background-color: #add6ff; color: #242424; }
treeview header button { background-color: #f3f3f3; border-color: #e4ecf8; color: #242424; }
"""


THEME_CSS = {
    "system": SYSTEM_CSS,
    "vscode-dark": VSCODE_DARK_CSS,
    "light": LIGHT_CSS,
}


TERMINAL_THEMES = {
    "vscode-dark": {
        "foreground": "#e4ecf8",
        "background": "#111a28",
        "cursor": "#f0f0f0",
        "highlight": "#264f78",
        "palette": (
            "#000000", "#cd3131", "#0dbc79", "#e5e510",
            "#2472c8", "#bc3fbc", "#11a8cd", "#e5e5e5",
            "#666666", "#f14c4c", "#23d18b", "#f5f543",
            "#3b8eea", "#d670d6", "#29b8db", "#e5e5e5",
        ),
    },
    "light": {
        "foreground": "#242424",
        "background": "#ffffff",
        "cursor": "#242424",
        "highlight": "#add6ff",
        "palette": (
            "#000000", "#cd3131", "#00bc00", "#949800",
            "#0451a5", "#bc05bc", "#0598bc", "#555555",
            "#666666", "#cd3131", "#14ce14", "#b5ba00",
            "#0451a5", "#bc05bc", "#0598bc", "#a5a5a5",
        ),
    },
    "system": {
        "foreground": "#e4ecf8",
        "background": "#111a28",
        "cursor": "#f0f0f0",
        "highlight": "#264f78",
        "palette": (
            "#000000", "#cd3131", "#0dbc79", "#e5e510",
            "#2472c8", "#bc3fbc", "#11a8cd", "#e5e5e5",
            "#666666", "#f14c4c", "#23d18b", "#f5f543",
            "#3b8eea", "#d670d6", "#29b8db", "#e5e5e5",
        ),
    },
}


for _theme in THEME_CSS:
    THEME_CSS[_theme] += b"""
.screen-reader, .screen-reader text { font-family: Sans; font-size: 13pt; }
button, entry { border-radius: 6px; }
button { padding: 5px 10px; }
headerbar button { padding: 3px 6px; }
notebook > header tab button { padding: 1px; }
.sidebar row:selected { box-shadow: inset 3px 0 #46a6ef; }
.sidebar row { padding: 3px; }
textview { padding: 6px; }
"""
THEME_CSS["vscode-dark"] += b".server-tags {color: #7bc5ef; font-size: 12px;}"

for _theme in THEME_CSS:
    THEME_CSS[_theme] += b"""
progressbar.metric progress, progressbar.metric-warning progress,
progressbar.metric trough, progressbar.metric-warning trough { min-height: 8px; border-radius: 4px; }
progressbar.metric progress { background-image: none; background-color: #23b996; border-color: #23b996; }
progressbar.metric-warning progress { background-image: none; background-color: #ef9b38; border-color: #ef9b38; }
"""
