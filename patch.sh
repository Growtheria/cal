#!/usr/bin/env bash
# Rebrands an upstream calrs checkout for Growtheria.
# Usage: ./patch.sh <path-to-calrs-checkout>
# Fails if any expected pattern is missing, so an upstream change is noticed.
set -euo pipefail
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

# 3. Dashboard sidebar: wordmark + crab logo, version label
replace "s|<img src=\"/brand-logo\" alt=\"\">\\s*<span class=\"sidebar-brand-name\">cal<b>rs</b></span>|<span class=\"sidebar-brand-name\">${BRAND}</span>|" templates/dashboard_base.html
replace 's|>calrs \{\{ sidebar.version \}\}</a>|>v{{ sidebar.version }}</a>|' templates/dashboard_base.html
replace 's|<span>calrs \{\{ sidebar.version \}\}</span>|<span>v{{ sidebar.version }}</span>|' templates/admin.html

# 4. Discreet source link on the login page (AGPL-3.0 section 13)
replace "s|(</div>\\s*)\\{% endblock %\\}\\s*\\z|\$1<p style=\"text-align:center;margin-top:1rem;font-size:0.65rem;opacity:0.3;\"><a href=\"${SOURCE_URL}\" style=\"color:var(--text-muted);text-decoration:none;\">source</a></p>\n{% endblock %}\n|" templates/auth/login.html

# 5. Emails: HTML footer link and signature
replace "s|<a href=\"https://cal.rs\"([^>]*)>calrs</a>|<a href=\"${BRAND_URL}\"\$1>${BRAND}</a>|" src/email/render.rs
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

echo "patch.sh: done"
