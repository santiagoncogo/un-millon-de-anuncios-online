export type Language = 'es' | 'fr' | 'en' | 'pt' | 'zh' | 'ar';
export type DraftState = 'draft' | 'queued' | 'sending' | 'received' | 'rejected' | 'auth_required' | 'conflict';
export interface Settings {
  language: Language;
  notifications: boolean;
  background: boolean;
  autoLaunch: boolean;
  maxCacheMb: number;
  downloadImages: boolean;
  autoSync: boolean;
  theme: 'light' | 'dark';
}
export interface Profile { id: number; name: string; email?: string; roles?: string[]; [key: string]: unknown }
export interface Attachment { id: string; name: string; mime: string; size: number; storedSize?: number; path?: string; url?: string }
export interface Receipt { state: string; post_id?: number; post_status?: string; message?: string; time?: number; [key: string]: unknown }
export interface Draft {
  id: string; accountId: string; fields: Record<string, string>; attachments: Attachment[];
  state: DraftState; createdAt: number; updatedAt: number; attempts: number; nextRetryAt: number;
  lastError?: string; receipt?: Receipt;
}
export interface Listing {
  id: string; title: string; url: string; excerpt?: string; body?: string;
  price?: string | number; currency?: string; category?: string; image?: string; localImage?: string;
  location?: string; downloadedAt?: number; language?: Language; [key: string]: unknown;
}
export interface Notice { id: string; title: string; body: string; url?: string; time: number; read: boolean; [key: string]: unknown }
export interface ConnectionState {
  online: boolean; syncing: boolean; lastSync: number; lastError: string;
  bridgeAvailable: boolean | null; authRequired?: boolean;
  authorizationState?: 'idle' | 'waiting' | 'expired' | 'error';
}
export interface DistributionInfo {
  channel: 'installer' | 'portable' | 'msix' | 'development';
  nativeMsix: boolean;
  testingOnly: boolean;
  supportsAutoLaunch: boolean;
  supportsNsisUpdates: boolean;
  packageVersion?: string;
}
export interface AppSnapshot {
  version: string; accountId: string; profile: Profile | null; settings: Settings;
  distribution: DistributionInfo;
  connection: ConnectionState; drafts: Draft[]; notices: Notice[]; favorites: string[];
  catalog: Listing[]; stats: { bytes: number; catalogCount: number; draftCount: number };
  bundleVersion: string;
  sessionExpiresAt?: number;
  catalogLanguage: Language;
  catalogCapturedAt: number;
  catalogBundled: boolean;
  guestDrafts?: Draft[];
  reminders?: import('./offline-reminders').LocalReminder[];
  remindersError?: string;
  accountView?: import('./account-snapshot').OfflineAccountView | null;
}
