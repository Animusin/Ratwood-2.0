import { beforeEach, describe, expect, it } from 'bun:test';
import { loadedMappings } from 'tgui/assets';

import { IMAGE_RETRY_DELAY, MESSAGE_TYPE_UNKNOWN } from './constants';
import { createMainPage, serializeMessage } from './model';
import { chatRenderer } from './renderer';

describe('chat message types', () => {
  beforeEach(() => {
    chatRenderer.loaded = true;
    chatRenderer.rootNode = document.createElement('div');
    chatRenderer.scrollNode = document.createElement('div');
    chatRenderer.scrollTracking = false;
    chatRenderer.page = createMainPage();
    chatRenderer.messages = [];
    chatRenderer.visibleMessages = [];
    chatRenderer.queue = [];
  });

  for (const type of [1, true, {}, [], null, undefined, '']) {
    it(`infers the category for type ${JSON.stringify(type)}`, () => {
      chatRenderer.processBatch(
        [{ type, html: '<span class="say">Hello</span>' }],
        { notifyListeners: false },
      );
      expect(chatRenderer.messages[0].type).toBe('localchat');
      expect(chatRenderer.rootNode.textContent).toBe('Hello');
    });
  }

  it('handles an invalid type in queued history, duplicate messages and rebuilds', () => {
    const payload = { type: 1, text: 'A restored chat message' };
    chatRenderer.loaded = false;
    chatRenderer.processBatch([payload], { prepend: true });
    chatRenderer.onStateLoaded();
    expect(chatRenderer.messages[0].type).toBe(MESSAGE_TYPE_UNKNOWN);
    expect(chatRenderer.rootNode.textContent).toBe(payload.text);

    chatRenderer.processBatch([payload], { notifyListeners: false });
    expect(chatRenderer.messages).toHaveLength(1);
    expect(chatRenderer.messages[0].times).toBe(2);
    const saved = chatRenderer.messages.map(serializeMessage);
    expect(saved[0].type).toBe(MESSAGE_TYPE_UNKNOWN);
    chatRenderer.rootNode.textContent = '';
    chatRenderer.messages = [];
    chatRenderer.visibleMessages = [];
    chatRenderer.processBatch(saved, {
      prepend: true,
      notifyListeners: false,
    });
    chatRenderer.rebuildChat();
    expect(chatRenderer.messages[0].type).toBe(MESSAGE_TYPE_UNKNOWN);
    expect(chatRenderer.messages[0].times).toBe(2);

    // Happy DOM does not implement scrolling into view.
    chatRenderer.messages[0].node.scrollIntoView = () => {};
    const page = createMainPage();
    page.acceptedTypes[MESSAGE_TYPE_UNKNOWN] = false;
    chatRenderer.changePage(page);
    expect(chatRenderer.visibleMessages).toHaveLength(0);
    chatRenderer.changePage(createMainPage());
    expect(chatRenderer.visibleMessages).toHaveLength(1);
  });

  it('filters live admin markup and preserves staff action links', () => {
    chatRenderer.processBatch(
      [
        {
          type: 'adminlog',
          html: '<b style="color: red">Ticket</b><a href="?admin_token=fixture">Open</a><a href="byond://?admin_token=fixture">Inspect</a><form><button>Untrusted controls</button></form>',
        },
      ],
      { notifyListeners: false },
    );
    const message = chatRenderer.rootNode;
    expect(message.querySelector('form')).toBeNull();
    expect(message.querySelector('b')?.getAttribute('style')).toBeNull();
    expect(message.querySelector('b')?.textContent).toBe('Ticket');
    expect(
      Array.from(message.querySelectorAll('a'), (link) =>
        link.getAttribute('href'),
      ),
    ).toEqual(['?admin_token=fixture', 'byond://?admin_token=fixture']);
  });

  for (const type of ['localchat', 'adminlog', 'ooc', undefined]) {
    it(`filters active markup in ${type} messages and persisted copies`, () => {
      chatRenderer.processBatch(
        [
          {
            type,
            html: '<div><b>hello</b><form><input></form><iframe></iframe><object></object><svg><image /></svg><img alt="portrait" src="?fixture=1" srcset="other.png" onerror="fixture" data-reload-n="-1"><span style="background-image:url(test.png)" onclick="fixture">world</span></div>',
          },
        ],
        { notifyListeners: false },
      );
      const root = chatRenderer.rootNode;
      expect(root.textContent).toContain('hello');
      expect(root.textContent).toContain('world');
      expect(
        root.querySelector(
          'input, form, iframe, object, svg, [src], [onerror], [onclick], [srcset], [style], [data-reload-n]',
        )?.outerHTML,
      ).toBeUndefined();
      expect(serializeMessage(chatRenderer.messages[0]).html).not.toContain(
        'fixture',
      );
    });
  }

  for (const src of [
    'byond://?fixture=1',
    'BYOND&#58;//?fixture=2',
    'custom:fixture',
    '//example.invalid/a.png',
    'https://example.invalid/profile.png',
    'https://unknown.invalid/assets/aa/asset.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.png',
    'data:image/svg+xml;base64,QQ==',
    'data:text/plain;base64,QQ==',
    'good.png?fixture',
  ]) {
    it(`removes a non-asset image source: ${src}`, () => {
      chatRenderer.processBatch([{ html: `<IMG SRC="${src}" alt="kept">` }], {
        notifyListeners: false,
      });
      expect(
        chatRenderer.rootNode.querySelector('img')?.getAttribute('alt'),
      ).toBe('kept');
      expect(
        chatRenderer.rootNode.querySelector('[src]')?.outerHTML,
      ).toBeUndefined();
    });
  }

  it('keeps escaped markup as text after serialization and restore', () => {
    chatRenderer.processBatch(
      [
        {
          html: '&lt;img src=&quot;fixture.png&quot;&gt;',
        },
      ],
      { notifyListeners: false },
    );
    const saved = serializeMessage(chatRenderer.messages[0]);
    chatRenderer.rootNode.textContent = '';
    chatRenderer.messages = [];
    chatRenderer.visibleMessages = [];
    chatRenderer.processBatch([{ ...saved, restored: true }], {
      notifyListeners: false,
    });
    expect(chatRenderer.rootNode.querySelectorAll('img')).toHaveLength(0);
    expect(chatRenderer.rootNode.textContent).toBe('<img src="fixture.png">');
  });

  it('handles incomplete nested markup and unknown component labels', () => {
    chatRenderer.processBatch(
      [
        {
          html: '<div data-component="NotAComponent"><table><tr><td>Report<img src="?fixture=1" onload="fixture">',
        },
      ],
      { notifyListeners: false },
    );
    expect(chatRenderer.rootNode.textContent).toContain('Report');
    expect(
      chatRenderer.rootNode.querySelectorAll('[src], [onload]'),
    ).toHaveLength(0);
  });

  it('keeps normal tooltip text and labels', () => {
    chatRenderer.processBatch(
      [
        {
          html: '<span data-component="Tooltip" data-content="Item description">Item</span>',
        },
      ],
      { notifyListeners: false },
    );
    expect(chatRenderer.rootNode.textContent).toContain('Item');
    expect(
      chatRenderer.rootNode
        .querySelector('[data-content]')
        ?.getAttribute('data-content'),
    ).toBe('Item description');
  });

  for (const [component, attribute, text] of [
    ['Tooltip', 'data-content', 'ABSORB: each tier adds 20%'],
    ['TooltipHTML', 'data-html', 'BLOCK: SLASH | STAB, RESIST: FIRE'],
  ]) {
    it(`keeps ${component} text with colons, also after a restore`, () => {
      const html = `<span data-component="${component}" ${attribute}="${text}">a belt</span>`;
      chatRenderer.processBatch([{ html }], { notifyListeners: false });
      const saved = serializeMessage(chatRenderer.messages[0]);
      const read = () =>
        chatRenderer.rootNode
          .querySelector('[data-component]')
          ?.getAttribute(attribute);
      expect(read()).toBe(text);
      chatRenderer.rootNode.textContent = '';
      chatRenderer.messages = [];
      chatRenderer.visibleMessages = [];
      chatRenderer.processBatch([{ ...saved, restored: true }], {
        notifyListeners: false,
      });
      expect(read()).toBe(text);
    });
  }

  it('restores legacy history without action links or active markup', () => {
    chatRenderer.processBatch(
      [
        {
          restored: true,
          html: '<a href="?fixture=1">Details</a><img src="?fixture=2"><b>Saved</b>',
        },
      ],
      { notifyListeners: false },
    );
    expect(chatRenderer.rootNode.textContent).toBe('DetailsSaved');
    expect(
      chatRenderer.rootNode.querySelector('a, [src]')?.outerHTML,
    ).toBeUndefined();
  });

  it('keeps chat formatting, local icons, server assets and inline PNGs', () => {
    const icons = [
      'item.png',
      '[0x2000001]',
      'https://example.invalid/assets/aa/asset.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.png',
      'data:image/png;base64,QQ==',
    ];
    loadedMappings['test-font.ttf'] =
      'https://example.invalid/assets/ab/asset.abcdef.ttf';
    try {
      chatRenderer.processBatch(
        [
          {
            html:
              '<span style="color: #a81324; position:fixed">Item</span>' +
              icons.map((src) => `<img src="${src}">`).join(''),
          },
        ],
        { notifyListeners: false },
      );
    } finally {
      delete loadedMappings['test-font.ttf'];
    }
    const root = chatRenderer.rootNode;
    expect(root.querySelector('span')?.getAttribute('style')).toContain(
      'color',
    );
    expect(root.querySelector('span')?.getAttribute('style')).not.toContain(
      'position',
    );
    expect(
      Array.from(root.querySelectorAll('img'), (img) =>
        img.getAttribute('src'),
      ),
    ).toEqual(icons);
  });

  // Styles the game itself sends: skill table, language icon, grips, names, emotes.
  for (const style of [
    'border-collapse: collapse; border: 1px solid #555555',
    'border-bottom: 1px solid #555555',
    'padding: 1px 4px; border-right: 1px solid #555555; color: #aaaaaa',
    'padding: 1px 4px; border-right: 1px solid #555555; white-space: nowrap',
    'position: relative; bottom: 4px',
    'margin-left: 1.2em',
    'color:#a81324; text-shadow:-1px -1px 0 #000,1px -1px 0 #000,-1px 1px 0 #000,1px 1px 0 #000',
    'color: white; font-style: italic; text-shadow: 0 0 6px #fff, 0 0 12px #fff',
  ]) {
    it(`keeps game message layout: ${style}`, () => {
      chatRenderer.processBatch(
        [{ html: `<table style="${style};"><tr><td>Row</td></tr></table>` }],
        { notifyListeners: false },
      );
      expect(
        chatRenderer.rootNode.querySelector('table')?.getAttribute('style'),
      ).toBe(style);
    });
  }

  for (const style of [
    'position: fixed',
    'position: absolute',
    'position: sticky',
    'bottom: 400px',
    'bottom: -4px',
    'top: 4px',
    'margin-top: -40px',
    'margin: 0 -9px',
    'padding: 500px',
    'z-index: 9',
    'border: 1px solid url(test.png)',
    'border-image: url(test.png)',
    'background: url(test.png)',
    'text-shadow: 0 0 900px #fff',
    'white-space: var(--x)',
    'margin: calc(1px)',
    'padding: 1px /* */',
    'padding: 1px !important',
    'padding: 1\\70 x',
  ]) {
    it(`removes unsafe layout: ${style}`, () => {
      chatRenderer.processBatch([{ html: `<b style="${style}">Text</b>` }], {
        notifyListeners: false,
      });
      expect(
        chatRenderer.rootNode.querySelector('b')?.getAttribute('style'),
      ).toBeNull();
    });
  }

  it('keeps examine dropdowns closed, without event handlers', () => {
    chatRenderer.processBatch(
      [
        {
          html: "<details ontoggle='fixture'><summary><span class='smallnotice'>Mechanics</span></summary>Repaired with a hammer</details>",
        },
      ],
      { notifyListeners: false },
    );
    const details = chatRenderer.rootNode.querySelector('details');
    expect(details?.querySelector('summary')?.textContent).toBe('Mechanics');
    expect(details?.textContent).toContain('Repaired with a hammer');
    expect(details?.attributes).toHaveLength(0);
  });

  for (const type of ['localchat', 'adminlog']) {
    it(`combines repeated ${type} messages that filtering rewrites`, () => {
      const html =
        "<span class='danger' style='color:red;'>The \"guard\" hits<BR>the wall</span>";
      for (let i = 0; i < 3; i++) {
        chatRenderer.processBatch([{ type, html }], { notifyListeners: false });
      }
      chatRenderer.processBatch([{ type, html: `${html}!` }], {
        notifyListeners: false,
      });
      expect(chatRenderer.messages[0].html).not.toBe(html);
      expect(chatRenderer.messages.map((message) => message.times)).toEqual([
        3,
        undefined,
      ]);
      expect(serializeMessage(chatRenderer.messages[0])).not.toHaveProperty(
        'sourceHtml',
      );
    });
  }

  const portraitStyle =
    'object-fit: cover; object-position: 47.5% 0%; transform: scale(1.25); transform-origin: 47.5% 0%';
  const renderPortrait = (src: string, type = 'localchat', style = '') => {
    chatRenderer.processBatch(
      [
        {
          type,
          html: `<div class='chat_headshot'><div class='chat_headshot_frame'><img src='${src}' style='${style}'/></div></div>`,
        },
      ],
      { notifyListeners: false },
    );
    return chatRenderer.rootNode.querySelector('img');
  };

  for (const src of [
    'https://i.gyazo.com/0123456789abcdef.png',
    'https://a.l3n.co/i/abc.jpg',
    'https://images2.imgbox.com/aa/bb/cc_o.png',
    'https://thumbs2.imgbox.com/aa/bb/cc_t.jpg',
    'https://files.catbox.moe/abc123.jpeg',
    'https://i.ibb.co/abc/My-Knight.png',
    'https://file.garden/abc/my%20knight.png',
  ]) {
    it(`shows a framed portrait: ${src}`, () => {
      const img = renderPortrait(src, 'localchat', `${portraitStyle};`);
      expect(img?.getAttribute('src')).toBe(src);
      expect(img?.getAttribute('style')).toBe(portraitStyle);
    });
  }

  for (const src of [
    'http://i.gyazo.com/a.png',
    'https://example.invalid/i.gyazo.com/a.png',
    'https://i.gyazo.com.example.invalid/a.png',
    'https://i.gyazo.com@example.invalid/a.png',
    'https://example.invalid\\i.gyazo.com/a.png',
    'https://notfile.garden/a.png',
    'https://ixgyazo.com/a.png',
    'https://i.gyazo.com/a.svg',
    'https://i.gyazo.com/a.png?viewer=1',
    'https://i.gyazo.com/a?.png',
    'https://i.gyazo.com/a#.png',
  ]) {
    it(`blocks a portrait link: ${src}`, () => {
      const img = renderPortrait(src, 'localchat', portraitStyle);
      expect(img?.hasAttribute('src')).toBe(false);
      expect(img?.hasAttribute('style')).toBe(false);
    });
  }

  it('allows portraits and their zoom only in the portrait box', () => {
    const src = 'https://i.gyazo.com/a.png';
    expect(renderPortrait(src, 'adminlog')?.hasAttribute('src')).toBe(false);
    chatRenderer.rootNode.textContent = '';
    chatRenderer.processBatch(
      [
        {
          html: `<img src="${src}"><div class="chat_headshot"><img src="${src}" style="${portraitStyle}"></div><b style="transform: scale(8)">Text</b>`,
        },
      ],
      { notifyListeners: false },
    );
    const [loose, unframed] = chatRenderer.rootNode.querySelectorAll('img');
    expect(loose.hasAttribute('src')).toBe(false);
    expect(unframed.getAttribute('src')).toBe(src);
    expect(chatRenderer.rootNode.querySelector('[style]')).toBeNull();
  });

  for (const style of [
    'transform: scale(80)',
    'transform: translate(9px)',
    'object-position: 9999% 0%',
    'transform: scale(2) rotate(9deg)',
  ]) {
    it(`removes portrait framing: ${style}`, () => {
      const img = renderPortrait(
        'https://i.gyazo.com/a.png',
        'localchat',
        style,
      );
      expect(img?.hasAttribute('src')).toBe(true);
      expect(img?.hasAttribute('style')).toBe(false);
    });
  }

  it('coalesces duplicate errors and never retries a changed source', async () => {
    const root = chatRenderer.rootNode;
    document.body.appendChild(root);
    try {
      chatRenderer.processBatch(
        [{ html: '<img src="first.png"><img src="second.png">' }],
        { notifyListeners: false },
      );
      const [first, second] = root.querySelectorAll('img');
      first.dispatchEvent(new Event('error'));
      first.dispatchEvent(new Event('error'));
      second.dispatchEvent(new Event('error'));
      second.removeAttribute('src');
      await new Promise((resolve) =>
        setTimeout(resolve, IMAGE_RETRY_DELAY + 30),
      );
      expect(first.getAttribute('src')).toBe('first.png#1');
      expect(second.hasAttribute('src')).toBe(false);
    } finally {
      root.remove();
    }
  });

  it('preserves explicit types and always displays internal messages', () => {
    chatRenderer.page.acceptedTypes.ooc = false;
    chatRenderer.processBatch(
      [
        { type: 'ooc', text: 'Hidden message' },
        { type: 'internal/reconnected' },
      ],
      { notifyListeners: false },
    );
    expect(chatRenderer.messages.map((message) => message.type)).toEqual([
      'ooc',
      'internal/reconnected',
    ]);
    expect(chatRenderer.visibleMessages).toHaveLength(1);
    expect(chatRenderer.visibleMessages[0].type).toBe('internal/reconnected');
  });
});
