import DOMPurify from 'dompurify';
import { loadedMappings } from 'tgui/assets';

const tags =
  'a b big blockquote br center code dd del details div dl dt em font h1 h2 h3 h4 h5 h6 hr i img ins kbd li ol p pre s small span strike strong sub summary sup table tbody td th thead tfoot tr tt u ul'.split(
    ' ',
  );
const historyTags = tags.filter((tag) => tag !== 'a');
const attributes =
  'align alt class color colspan face height href rowspan size src style title width data-component data-position data-content data-html'.split(
    ' ',
  );
const allowedTags = new Set(tags);
const allowedAttributes = new Set(attributes);
const chatLink = /^(?:https?:\/\/|mailto:|byond:\/\/\?|\?)/i;
const presentation =
  /^(?:color|background-color|font-size|font-weight|font-style|text-align|text-decoration|vertical-align|image-rendering|width|height)\s*:\s*[-#a-z0-9.% ]+$/i;

// Spacing and borders used by game messages. Offsets stay small and never
// negative, so a message cannot be moved over another one.
const size = '(?:0|\\d{1,2}px|\\d(?:\\.\\d+)?em)';
const color = '(?:#[\\da-f]{3,8}|[a-z]+)';
const shadow = `-?${size} -?${size}(?: ${size})? ${color}`;
const layout = new RegExp(
  `^(?:${[
    'border-collapse\\s*:\\s*(?:collapse|separate)',
    `border(?:-(?:top|right|bottom|left))?\\s*:\\s*${size} (?:solid|dashed|dotted|double) ${color}`,
    `(?:margin|padding)(?:-(?:top|right|bottom|left))?\\s*:\\s*${size}(?: ${size}){0,3}`,
    'white-space\\s*:\\s*(?:normal|nowrap|pre|pre-wrap)',
    'position\\s*:\\s*relative',
    'bottom\\s*:\\s*\\dpx',
    `text-shadow\\s*:\\s*${shadow}(?:\\s*,\\s*${shadow}){0,3}`,
  ].join('|')})$`,
  'i',
);

// BYOND icon references, local resources and the webroot asset transport.
// A Topic link can be valid on an anchor, never as an image resource.
const iconSource = /^\[0x[\da-f]+\]$/i;
const localImage = /^[a-z0-9_.-]+\.(?:png|gif|jpe?g|webp|dmi)$/i;
const webrootImage =
  /^(https?:\/\/[a-z0-9.-]+(?::\d+)?\/(?:[a-z0-9_-]+\/)*)[a-f0-9]{2}\/asset\.[a-f0-9]{32,64}\.(?:png|gif|jpe?g|webp|dmi)$/i;
const inlineImage = /^data:image\/png;base64,[a-z0-9+/]+={0,2}$/i;

// Character portraits. Must name the same hosts and extensions as
// valid_headshot_link() in DM. Any other host could log who looks at it.
const portraitImage =
  /^https:\/\/(?:i\.gyazo\.com|[a-z0-9]\.l3n\.co|(?:images2|thumbs2)\.imgbox\.com|files\.catbox\.moe|i\.ibb\.co|file\.garden)\/[^?#\\]+\.(?:png|jpe?g)$/;
// Framing from headshot_picture_style() in DM: zoom is 1 to 8.
const percent = '\\d{1,3}(?:\\.\\d)?%';
const framing = new RegExp(
  `^(?:object-fit: cover|(?:object-position|transform-origin): ${percent} ${percent}|transform: scale\\([1-8](?:\\.\\d{1,2})?\\))$`,
);

function isPortrait(element: Element, src: string) {
  // .chat_headshot limits the size of the picture.
  return portraitImage.test(src) && !!element.closest('.chat_headshot');
}

export function isChatAsset(src: string) {
  if (localImage.test(src) || iconSource.test(src)) {
    return true;
  }
  // The panel receives the server's own resource mappings at initialization.
  // Never authorize a network origin based on a filename alone.
  const base = webrootImage.exec(src)?.[1];
  return (
    !!base && Object.values(loadedMappings).some((url) => url.startsWith(base))
  );
}

export function renderChatMarkup(
  node: HTMLElement,
  html: string,
  admin: boolean,
  restored: boolean,
): string {
  // A detached div in the live document can start requests before filtering.
  // Keep the entire tree in the template's inert document until it is safe.
  const template = document.createElement('template');
  if (!DOMPurify.isSupported || !template.content) {
    node.textContent = html;
    return node.innerHTML;
  }
  template.innerHTML = html;
  const box = template.content.ownerDocument.createElement('div');
  box.appendChild(template.content);
  DOMPurify.sanitize(box, {
    IN_PLACE: true,
    ALLOWED_TAGS: restored ? historyTags : tags,
    ALLOWED_ATTR: attributes,
    ALLOW_DATA_ATTR: false,
    ALLOW_ARIA_ATTR: false,
    // Tooltip text, not links: a colon in it is normal. TooltipHTML sanitizes
    // its own markup and Tooltip shows plain text.
    ADD_URI_SAFE_ATTR: ['data-content', 'data-html'],
    ALLOWED_URI_REGEXP: /^(?:https?:\/\/|mailto:|byond:\/\/\?|\?|[^:]+$)/i,
  });
  // Validate a static snapshot too. Some DOM implementations skip siblings
  // when a sanitizer removes multiple adjacent elements during traversal.
  for (const element of Array.from(box.querySelectorAll('*'))) {
    let framed = false;
    if (
      element.namespaceURI !== 'http://www.w3.org/1999/xhtml' ||
      !allowedTags.has(element.localName) ||
      (restored && element.localName === 'a')
    ) {
      element.replaceWith(element.textContent || '');
      continue;
    }
    for (const attr of Array.from(element.attributes)) {
      if (!allowedAttributes.has(attr.name)) {
        element.removeAttributeNode(attr);
      }
    }
    if (element.hasAttribute('src')) {
      const src = element.getAttribute('src') || '';
      const portrait = !admin && isPortrait(element, src);
      if (
        element.localName !== 'img' ||
        !(isChatAsset(src) || inlineImage.test(src) || portrait)
      ) {
        element.removeAttribute('src');
      } else {
        // The frame crops its picture, so zoom cannot cover other messages.
        framed =
          portrait &&
          !!element.parentElement?.classList.contains('chat_headshot_frame');
      }
    }
    if (
      element.hasAttribute('href') &&
      (element.localName !== 'a' ||
        !chatLink.test(element.getAttribute('href') || ''))
    ) {
      element.removeAttribute('href');
    }
    const style = element.getAttribute('style');
    if (style) {
      const safe = admin
        ? []
        : style
            .split(';')
            .map((rule) => rule.trim())
            .filter(
              (rule) =>
                presentation.test(rule) ||
                layout.test(rule) ||
                (framed && framing.test(rule)),
            );
      if (safe.length) {
        element.setAttribute('style', safe.join('; '));
      } else {
        element.removeAttribute('style');
      }
    }
  }
  while (box.firstChild) {
    node.appendChild(box.firstChild);
  }
  return node.innerHTML;
}
