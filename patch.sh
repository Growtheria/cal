#!/usr/bin/env bash
# Rebrands an upstream calrs checkout for Growtheria.
# Usage: ./patch.sh <path-to-calrs-checkout>
# Fails if any expected pattern is missing, so an upstream change is noticed.
set -euo pipefail
THEME="$(cd "$(dirname "$0")" && pwd)/theme"
cd "$1"

BRAND="Growtheria"
BRAND_URL="https://growtheria.com"
SOURCE_URL="https://github.com/growtheria/cal"

# replace <perl-substitution> <files...> — must change at least one file
replace() {
  local expr="$1"; shift
  local changed=0
  for f in "$@"; do
    local before; before=$(sha1sum "$f")
    perl -0777 -pi -e "$expr" "$f"
    [ "$before" != "$(sha1sum "$f")" ] && changed=1
  done
  if [ "$changed" -eq 0 ]; then
    echo "patch.sh: no match for: $expr" >&2
    exit 1
  fi
}

# 1. "Powered by calrs" footers on public pages: removed
replace 's|\{% block footer %\}<div class="powered">.*?</div>\{% endblock %\}|{% block footer %}{% endblock %}|s' templates/base.html
replace 's|\{% block footer %\}<div class="lp-foot">.*?</div>\{% endblock %\}|{% block footer %}{% endblock %}|s' templates/profile.html templates/team_profile.html

# 2. Browser tab titles
replace "s|<title>\\{% block title %\\}calrs\\{% endblock %\\}</title>|<title>{% block title %}${BRAND}{% endblock %}</title>|" templates/base.html
replace "s/(, | — )calrs\\{% endblock %\\}/\$1${BRAND}{% endblock %}/g" $(grep -rlE '(, | — )calrs\{% endblock %\}' templates)

# 3. Dashboard sidebar: wordmark (the logo image is /brand-logo, replaced in 8), version label
replace "s|<span class=\"sidebar-brand-name\">cal<b>rs</b></span>|<span class=\"sidebar-brand-name\">${BRAND}</span>|" templates/dashboard_base.html
replace 's|>calrs \{\{ sidebar.version \}\}</a>|>v{{ sidebar.version }}</a>|' templates/dashboard_base.html
replace 's|<span>calrs \{\{ sidebar.version \}\}</span>|<span>v{{ sidebar.version }}</span>|' templates/admin.html

# 4. Discreet source link on the login page (AGPL-3.0 section 13)
replace "s|(</div>\\s*)\\{% endblock %\\}\\s*\\z|\$1<p style=\"text-align:center;margin-top:1rem;font-size:0.65rem;opacity:0.3;\"><a href=\"${SOURCE_URL}\" style=\"color:var(--text-muted);text-decoration:none;\">source</a></p>\n{% endblock %}\n|" templates/auth/login.html

# 5. Emails: signature (the HTML layout and its footer link are replaced in 9)
replace "s/^(email-signature = — )calrs\$/\$1${BRAND}/m" i18n/*/main.ftl

# 6. Remaining "calrs" in UI text (all languages). Skips env vars, headers,
#    code samples, URLs and CLI commands.
replace "s/(?<![\\w\\/.<>\`-])calrs(?![\\w-])(?! (?:user|config|sync|source|booking|resource|event-type|calendar|serve)\\b)/${BRAND}/g" i18n/*/main.ftl

# 7. No light flash between pages in dark mode. Cloudflare Rocket Loader defers
#    every script, so the early theme script ran after the first paint;
#    data-cfasync="false" makes Rocket Loader leave it alone. Same-site
#    navigations also cross-fade where supported (View Transitions).
replace 's|  <script>\n(  // Apply theme ASAP to avoid flash\.)|  <script data-cfasync="false">\n$1|' templates/base.html
replace 's|(  <style>\n)(    \@font-face \{)|$1    \@media (prefers-reduced-motion: no-preference) { \@view-transition { navigation: auto; } }\n$2|' templates/base.html

# 8. Website look (growtheria.com design system, see theme/growtheria.css).
#    One stylesheet after base.html's own styles and /accent.css; Open Sans
#    replaces Inter under the same font URLs; Growtheria logo replaces the crab.
{ echo '{% raw %}<style>'; cat "$THEME/growtheria.css"; echo '</style>{% endraw %}'; } > templates/partials/growtheria_theme.html
replace 's|(  <link rel="stylesheet" href="/accent.css">\n)|$1  {% include "partials/growtheria_theme.html" %}\n|' templates/base.html
cp "$THEME/open-sans-latin.woff2" assets/inter-latin.woff2
cp "$THEME/open-sans-latin-ext.woff2" assets/inter-latin-ext.woff2
cp "$THEME/logo.png" assets/calrs.png
replace 's|(    \.logo, \.powered, \.theme-pill, #theme-toggle \{ display: none !important; \}\n)|$1    body::before, body::after { display: none !important; }\n|' templates/base.html
#    Dark (navy, like the website) when the visitor never chose a theme;
#    "system" is now stored, so it keeps following the OS.
replace "s#\(localStorage.getItem\('calrs_theme'\) \|\| ''\)#(localStorage.getItem('calrs_theme') || 'dark')#" templates/base.html
replace "s#return localStorage.getItem\('calrs_theme'\) \|\| 'system';#return localStorage.getItem('calrs_theme') || 'dark';#" templates/base.html
replace "s#var current = localStorage.getItem\('calrs_theme'\) \|\| 'system';#var current = localStorage.getItem('calrs_theme') || 'dark';#" templates/settings.html
replace "s#localStorage.removeItem\('calrs_theme'\);#localStorage.setItem('calrs_theme', 'system');#" templates/settings.html

# 9. Emails: Growtheria layout (theme/email.html: navy header and footer,
#    white sheet) and brand colours instead of Tailwind's.
TPL="$THEME/email.html" replace 'BEGIN { local $/; open my $f, "<", $ENV{TPL} or die; $t = <$f>; $t =~ s{\s+\z}{} } s|r##"<!DOCTYPE html>.*?</html>"##|r##"$t"##|s' src/email/render.rs
#    Email buttons: website primary navy, destructive ones stay red.
replace 's/(color: "#)(?:16a34a|3b82f6|6366f1|d97706)("\.to_string\(\))/${1}0c1a33$2/g' src/email/*.rs
replace 's/#16a34a/#8da334/gi; s/#dc2626/#b9404f/gi; s/#(?:f59e0b|d97706)/#e2a83b/gi; s/#(?:3b82f6|6366f1)/#2a9ea3/gi; s/#(?:6b7280|4b5563|374151)/#4a5470/gi; s/#111827/#0c1a33/gi; s/#(?:e5e7eb|f0f0f3)/#d7dbe2/gi; s/#f8f9fa/#f4f5f7/gi; s/#9ca3af/#8a93a6/gi; s/border-radius:6px;font-weight:600;font-size:14px;/border-radius:10px;font-weight:600;font-size:15px;/g' src/email/*.rs

echo "patch.sh: done"
