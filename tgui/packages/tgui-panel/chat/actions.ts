/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import { storage } from 'common/storage';
import DOMPurify from 'dompurify';
import { store } from 'tgui/events/store';

import {
  chatAtom,
  type ChatState,
  currentPageAtom,
  initialChatState,
  mainPage,
} from './atoms';
import { MAX_PERSISTED_MESSAGES, MESSAGE_SAVE_INTERVAL } from './constants';
import { decodeChatHistory, encodeChatHistory } from './history';
import {
  canPageAcceptType,
  createMessage,
  createPage,
  serializeMessage,
} from './model';
import { chatRenderer } from './renderer';
import { SequenceTracker } from './sequences';
import type { Page } from './types';

// List of blacklisted tags
const FORBID_TAGS = ['a', 'iframe', 'link', 'video'];

/** Set once the stored chat is restored, unread counts are only trusted after that */
let loaded = false;
let saving = false;
let restarting = false;
let scheduled: number | null = null;
let scheduledAsFrame = false;
let historyPending: ChatMessage[] = [];
const messagesPending: ChatMessage[] = [];
const sequences = new SequenceTracker();

const CHAT_HISTORY_KEY = 'chat-messages';
const COMPRESSED_CHAT_HISTORY_KEY = 'chat-messages-gzip';
const MESSAGES_PER_FRAME = 64;

type ChatMessage = { html?: string };

const loadChatHistory = async () => {
  try {
    const compressed = await storage.get(COMPRESSED_CHAT_HISTORY_KEY);
    const history = await decodeChatHistory(compressed);
    if (history) {
      return history;
    }
  } catch (error) {
    console.warn('Failed to load compressed chat history', error);
  }
  return storage.get(CHAT_HISTORY_KEY).then(decodeChatHistory);
};

function showStorageProblem(message: string): void {
  const title = document.createElement('b');
  title.textContent = 'Chat storage problem';

  const box = document.createElement('span');
  box.className = 'warning';
  box.append(title, document.createElement('br'), message);

  messagesPending.push(
    createMessage({
      type: 'internal/storage',
      html: box.outerHTML,
    }),
  );
  scheduleMessages();
}

const pendingCount = () => historyPending.length + messagesPending.length;

const flushMessages = (limit = pendingCount()) => {
  if (!loaded || !chatRenderer.isReady()) {
    return;
  }

  if (historyPending.length) {
    const batch = historyPending.splice(0, limit);
    for (const message of batch) {
      if (message.html) {
        message.html = DOMPurify.sanitize(message.html, { FORBID_TAGS });
      }
    }
    chatRenderer.processBatch(batch, { notifyListeners: false });
    limit -= batch.length;
  }

  if (limit > 0 && messagesPending.length) {
    chatRenderer.processBatch(messagesPending.splice(0, limit));
  }
};

const scheduleMessages = () => {
  if (!loaded || scheduled !== null || !pendingCount()) {
    return;
  }
  const flushFrame = () => {
    scheduled = null;
    flushMessages(MESSAGES_PER_FRAME);
    scheduleMessages();
  };
  scheduledAsFrame = !document.hidden;
  scheduled = scheduledAsFrame
    ? requestAnimationFrame(flushFrame)
    : window.setTimeout(flushFrame, 16);
};

document.addEventListener('visibilitychange', () => {
  if (scheduled !== null) {
    if (scheduledAsFrame) {
      cancelAnimationFrame(scheduled);
    } else {
      clearTimeout(scheduled);
    }
    scheduled = null;
  }
  scheduleMessages();
});

storage.subscribe((diagnostic) => {
  if (diagnostic.level !== 'info') {
    showStorageProblem(diagnostic.message);
  }
});

chatRenderer.events.on('batchProcessed', (countByType) => {
  // Use this flag to workaround unread messages caused by
  // loading them from storage. Side effect of that, is that
  // message count can not be trusted, only unread count.
  if (loaded) {
    updateMessageCount(countByType);
  }
});

chatRenderer.events.on('scrollTrackingChanged', changeScrollTracking);

/** Applies a chat state change and shows the resulting current page */
function setChatAndPage(update: (state: ChatState) => ChatState): void {
  flushMessages();
  store.set(chatAtom, update);
  chatRenderer.changePage(store.get(currentPageAtom));
}

/** Replaces one page with a copy that has the given changes */
function withPage(
  state: ChatState,
  pageId: string,
  update: Partial<Page>,
): ChatState {
  return {
    ...state,
    pageById: {
      ...state.pageById,
      [pageId]: {
        ...state.pageById[pageId],
        ...update,
      },
    },
  };
}

export function chatMessage(payload: string): void {
  let message;
  try {
    message = JSON.parse(payload);
  } catch {
    return;
  }

  if (!message?.content) {
    return;
  }

  const { show, request } = sequences.receive(message.sequence);
  for (const missing of request) {
    Byond.sendMessage('chat/resend', missing);
  }
  if (show) {
    messagesPending.push(message.content);
    scheduleMessages();
  }
}

export async function saveChatToStorage(immediate = false): Promise<void> {
  if (
    !loaded ||
    !chatRenderer.isReady() ||
    (!immediate && (saving || restarting || historyPending.length))
  ) {
    return;
  }

  if (immediate) {
    flushMessages();
  }
  const state = store.get(chatAtom);
  const messages = chatRenderer.messages
    .slice(-MAX_PERSISTED_MESSAGES)
    .map(serializeMessage);

  if (immediate) {
    // The server can disconnect this panel before compression completes.
    restarting = true;
  } else {
    saving = true;
  }

  try {
    const history = immediate ? messages : await encodeChatHistory(messages);
    if (!immediate && restarting) {
      return;
    }

    if (typeof history === 'string') {
      await Promise.all([
        storage.set('chat-state', state),
        storage.set(COMPRESSED_CHAT_HISTORY_KEY, history),
      ]);
    } else {
      await Promise.all([
        storage.set('chat-state', state),
        storage.set(CHAT_HISTORY_KEY, history),
      ]);
      // Keep the previous snapshot available until the replacement is stored.
      await storage.remove(COMPRESSED_CHAT_HISTORY_KEY);
    }
  } catch (error) {
    console.warn('Failed to save chat history', error);
  } finally {
    if (!immediate) {
      saving = false;
    }
  }
}

/** Restores the saved chat messages and tabs, then starts saving them */
export async function loadChatFromStorage(): Promise<void> {
  let state;
  try {
    let messages;
    [state, messages] = await Promise.all([
      storage.get('chat-state'),
      loadChatHistory(),
    ]);
    if (state && state.version <= 4) {
      state = undefined;
    } else if (messages) {
      historyPending = [
        ...messages,
        createMessage({ type: 'internal/reconnected' }),
      ];
    }
  } catch {
    showStorageProblem(
      "Your saved chat couldn't be loaded, so chat is starting fresh.",
    );
    state = undefined;
  }
  loadChat(state);
}

function loadChat(payload: ChatState | undefined): void {
  // Validate version and/or migrate state
  if (payload?.version === initialChatState.version) {
    for (const page of Object.values(payload.pageById)) {
      // Enable any filters that are not explicitly set, that are
      // enabled by default on the main page.
      for (const type of Object.keys(mainPage.acceptedTypes)) {
        if (page.acceptedTypes[type] === undefined) {
          page.acceptedTypes[type] = mainPage.acceptedTypes[type];
        }
      }
      page.unreadCount = 0;
    }
    store.set(chatAtom, (state) => ({
      ...state,
      ...payload,
    }));
  }
  chatRenderer.changePage(store.get(currentPageAtom));
  chatRenderer.onStateLoaded();
  if (!loaded) {
    setInterval(() => {
      void saveChatToStorage();
    }, MESSAGE_SAVE_INTERVAL);
  }
  loaded = true;
  scheduleMessages();
}

function changeScrollTracking(scrollTracking: boolean): void {
  store.set(chatAtom, (state) =>
    scrollTracking
      ? withPage({ ...state, scrollTracking }, state.currentPageId, {
          unreadCount: 0,
        })
      : { ...state, scrollTracking },
  );
}

function updateMessageCount(countByType: Record<string, number>): void {
  store.set(chatAtom, (state) => {
    const currentPage = state.pageById[state.currentPageId];
    const nextPageById = { ...state.pageById };
    for (const id of state.pages) {
      const page = state.pageById[id];
      let unreadCount = 0;
      for (const type of Object.keys(countByType)) {
        // Message does not belong here
        if (!canPageAcceptType(page, type)) {
          continue;
        }
        // Current page is scroll tracked
        if (page === currentPage && state.scrollTracking) {
          continue;
        }
        // This page received the same message which we can read
        // on the current page.
        if (page !== currentPage && canPageAcceptType(currentPage, type)) {
          continue;
        }
        unreadCount += countByType[type];
      }
      if (unreadCount > 0) {
        nextPageById[page.id] = {
          ...page,
          unreadCount: page.unreadCount + unreadCount,
        };
      }
    }
    return {
      ...state,
      pageById: nextPageById,
    };
  });
}

export function addChatPage(): void {
  const page = createPage();
  setChatAndPage((state) => ({
    ...state,
    currentPageId: page.id,
    pages: [...state.pages, page.id],
    pageById: {
      ...state.pageById,
      [page.id]: page,
    },
  }));
}

/** Replaces all chat tabs with imported ones */
export function importChatPages(pageById: Record<string, Page>): void {
  const pages = Object.keys(pageById);
  if (!pages.length) {
    return;
  }
  setChatAndPage((state) => ({
    ...state,
    currentPageId: pages[0],
    pages,
    pageById: { ...pageById },
  }));
}

export function changeChatPage(pageId: string): void {
  setChatAndPage((state) => ({
    ...withPage(state, pageId, { unreadCount: 0 }),
    currentPageId: pageId,
  }));
}

export function updateChatPage(pageId: string, update: Partial<Page>): void {
  store.set(chatAtom, (state) => withPage(state, pageId, update));
}

export function toggleAcceptedType(pageId: string, type: string): void {
  setChatAndPage((state) =>
    withPage(state, pageId, {
      acceptedTypes: {
        ...state.pageById[pageId].acceptedTypes,
        [type]: !state.pageById[pageId].acceptedTypes[type],
      },
    }),
  );
}

export function removeChatPage(pageId: string): void {
  setChatAndPage((state) => {
    const pageById = { ...state.pageById };
    delete pageById[pageId];
    let pages = state.pages.filter((id) => id !== pageId);
    let currentPageId = state.currentPageId;
    if (pages.length === 0) {
      pages = [mainPage.id];
      pageById[mainPage.id] = mainPage;
      currentPageId = mainPage.id;
    }
    if (!currentPageId || currentPageId === pageId) {
      currentPageId = pages[0];
    }
    return { ...state, currentPageId, pages, pageById };
  });
}

/** Swaps a tab with its neighbour, never moving the leftmost (main) tab */
export function moveChatPage(pageId: string, offset: -1 | 1): void {
  setChatAndPage((state) => {
    const fromIndex = state.pages.indexOf(pageId);
    const toIndex = fromIndex + offset;
    if (fromIndex <= 0 || toIndex <= 0 || toIndex >= state.pages.length) {
      return state;
    }
    const pages = [...state.pages];
    pages[fromIndex] = pages[toIndex];
    pages[toIndex] = pageId;
    return { ...state, pages };
  });
}

export function clearChat(): void {
  historyPending = [];
  messagesPending.length = 0;
  chatRenderer.clearChat();
}

export function saveChatToDisk(): void {
  flushMessages();
  chatRenderer.saveToDisk();
}
