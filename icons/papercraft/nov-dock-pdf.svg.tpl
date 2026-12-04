<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>PDF document</title>
  <desc>A pale page seen from the front with its top corner folded over, a few lines of text, and a band in the theme's red across it with PDF in paper-colored letters, each piece with a hard shadow, on a transparent background.</desc>
  <g transform="translate(256 256) scale(1.1) translate(-256 -256)">
    <!-- The page, its top right corner folded down. -->
    <path d="M140 60H318L392 134V428Q392 448 372 448H140Q120 448 120 428V80Q120 60 140 60Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <path d="M140 60H318L392 134V428Q392 448 372 448H140Q120 448 120 428V80Q120 60 140 60Z" fill="{{ icon_paper }}"/>
    <path d="M318 60V114Q318 134 338 134H392Z" fill="{{ icon_ink }}" opacity=".45"/>
    <g fill="{{ icon_ink }}">
      <rect x="152" y="98" width="128" height="16" rx="8"/>
      <rect x="152" y="134" width="132" height="16" rx="8" opacity=".55"/>
      <rect x="152" y="170" width="200" height="16" rx="8" opacity=".55"/>
      <rect x="152" y="206" width="168" height="16" rx="8" opacity=".55"/>
    </g>
    <!-- The band, wider than the page, with PDF on it. -->
    <rect x="84" y="262" width="344" height="134" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="84" y="262" width="344" height="134" rx="20" fill="{{ icon_red }}"/>
    <g fill="none" stroke="{{ icon_paper }}" stroke-width="22" stroke-linecap="round" stroke-linejoin="round">
      <path d="M140 366V294H168Q196 294 196 319Q196 344 168 344H140"/>
      <path d="M230 294V366H250Q288 366 288 330Q288 294 250 294Z"/>
      <path d="M374 294H324V366M324 331H362"/>
    </g>
  </g>
</svg>
