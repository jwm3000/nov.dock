<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Downloads</title>
  <desc>The Downloads folder seen from the front: a back with its tab and a wide front panel with an arrow pressed into it, pointing down into a tray, each with a hard shadow, on a transparent background.</desc>
  <defs>
    <linearGradient id="front" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.08) translate(-256 -260)">
  <!-- Back of the folder with its tab, as the Files icon draws it. -->
  <path d="M56 118Q56 98 76 98H168Q178 98 184 106L198 126H436Q456 126 456 146V392Q456 412 436 412H76Q56 412 56 392Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
  <path d="M56 118Q56 98 76 98H168Q178 98 184 106L198 126H436Q456 126 456 146V392Q456 412 436 412H76Q56 412 56 392Z" fill="{{ icon_mark }}"/>
  <!-- The front panel, taller than the Files icon's so the arrow has room. -->
  <rect x="56" y="170" width="400" height="252" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
  <rect x="56" y="170" width="400" height="252" rx="20" fill="url(#front)"/>
  <!-- A small arrow and its tray, in paper with a hard shadow. -->
  <g fill="{{ icon_shadow }}" transform="translate(0 5) translate(256 300) scale(.7) translate(-256 -300)">
    <rect x="236" y="204" width="40" height="104" rx="12"/>
    <path d="M192 286Q184 286 189 293L246 360Q256 372 266 360L323 293Q328 286 320 286Z"/>
    <rect x="176" y="378" width="160" height="18" rx="9"/>
  </g>
  <g fill="{{ icon_paper }}" transform="translate(256 300) scale(.7) translate(-256 -300)">
    <rect x="236" y="204" width="40" height="104" rx="12"/>
    <path d="M192 286Q184 286 189 293L246 360Q256 372 266 360L323 293Q328 286 320 286Z"/>
    <rect x="176" y="378" width="160" height="18" rx="9"/>
  </g>
  </g>
</svg>
