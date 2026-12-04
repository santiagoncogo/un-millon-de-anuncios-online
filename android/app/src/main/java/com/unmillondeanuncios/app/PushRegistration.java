package com.unmillondeanuncios.app;

/** Decisions shared by registration, acknowledgements and incoming notifications. */
final class PushRegistration {
    static final int PROTOCOL = 54;
    static final long REFRESH_MS = 6L * 60 * 60 * 1000;
    private PushRegistration() {}

    static boolean fresh(String saved, String expected, long savedAt, long expiresAt,
                         long now) {
        return saved != null && saved.equals(expected) && savedAt > 0 && now >= savedAt
                && now - savedAt < REFRESH_MS && expiresAt > now / 1000 + 300;
    }

    static boolean acknowledges(boolean success, int protocol, String installation,
                                String expectedInstallation, String binding, long user,
                                long expectedUser, long expiresAt, long now) {
        return success && protocol == PROTOCOL && expectedInstallation.equals(installation)
                && user == expectedUser
                && (expectedUser > 0 ? "account" : "public").equals(binding)
                && expiresAt > now / 1000;
    }

    static boolean accepts(String audience, String recipient, long currentUser) {
        String mode = audience == null ? "" : audience;
        String id = recipient == null ? "" : recipient;
        if (!mode.isEmpty() && !"public".equals(mode) && !"private".equals(mode)) return false;
        boolean privateMessage = "private".equals(mode) || !id.isEmpty() && !"0".equals(id);
        if ("public".equals(mode) && privateMessage) return false;
        if (!privateMessage) return true;
        if (!id.matches("[1-9][0-9]{0,18}")) return false;
        try { return currentUser > 0 && Long.parseLong(id) == currentUser; }
        catch (NumberFormatException ignored) { return false; }
    }
}
