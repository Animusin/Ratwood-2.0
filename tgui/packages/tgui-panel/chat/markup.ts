import DOMPurify from 'dompurify';
import { loadedMappings } from 'tgui/assets';

const tags =
  'a b big blockquote br center code dd del div dl dt em font h1 h2 h3 h4 h5 h6 hr i img ins kbd li ol p pre s small span strike strong sub sup table tbody td th thead tfoot tr tt u ul'.split(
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

// BYOND icon references, local resources and the webroot asset transport.
// A Topic link can be valid on an anchor, never as an image resource.
const iconSource = /^\[0x[\da-f]+\]$/i;
const localImage = /^[a-z0-9_.-]+\.(?:png|gif|jpe?g|webp|dmi)$/i;
const webrootImage =
  /^(https?:\/\/[a-z0-9.-]+(?::\d+)?\/(?:[a-z0-9_-]+\/)*)[a-f0-9]{2}\/asset\.[a-f0-9]{32,64}\.(?:png|gif|jpe?g|webp|dmi)$/i;
const inlineImage = /^data:image\/png;base64,[a-z0-9+/]+={0,2}$/i;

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
    ALLOWED_URI_REGEXP: /^(?:https?:\/\/|mailto:|byond:\/\/\?|\?|[^:]+$)/i,
  });
  // Validate a static snapshot too. Some DOM implementations skip siblings
  // when a sanitizer removes multiple adjacent elements during traversal.
  for (const element of Array.from(box.querySelectorAll('*'))) {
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
      if (
        element.localName !== 'img' ||
        !(isChatAsset(src) || inlineImage.test(src))
      ) {
        element.removeAttribute('src');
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
            .filter((rule) => presentation.test(rule));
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
