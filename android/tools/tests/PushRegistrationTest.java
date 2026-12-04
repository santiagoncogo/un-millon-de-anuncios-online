package com.unmillondeanuncios.app;

/** Exercises the production acknowledgement and recipient policy without Android or network. */
public final class PushRegistrationTest {
    private static int checks;
    private static void check(String name, boolean ok) {
        checks++;
        if (!ok) throw new AssertionError(name);
        System.out.println("PASS " + name);
    }

    public static void main(String[] args) {
        long now = 1_800_000_000_000L, future = now / 1000 + 3600;
        check("A recent confirmed registration is reused", PushRegistration.fresh("same", "same", now - 1000, future, now));
        check("A renewed session needs a different registration", !PushRegistration.fresh("old-cookie", "new-cookie", now - 1000, future, now));
        check("A rotated FCM token must be registered", !PushRegistration.fresh("old-token", "new-token", now - 1000, future, now));
        check("Changing language invalidates registration", !PushRegistration.fresh("es", "ar", now - 1000, future, now));
        check("An unacknowledged registration is not fresh", !PushRegistration.fresh(null, "key", now - 1000, future, now));
        check("The six-hour refresh boundary is not skipped", !PushRegistration.fresh("key", "key", now - PushRegistration.REFRESH_MS, future, now));
        check("An almost expired server lease is renewed", !PushRegistration.fresh("key", "key", now - 1000, now / 1000 + 300, now));
        check("A backwards clock cannot postpone renewal", !PushRegistration.fresh("key", "key", now + 1000, future, now));
        check("Confirmed public binding is acknowledged", PushRegistration.acknowledges(true, 54, "device", "device", "public", 0, 0, future, now));
        check("Confirmed account binding is acknowledged", PushRegistration.acknowledges(true, 54, "device", "device", "account", 41, 41, future, now));
        check("Legacy server success cannot masquerade as authenticated binding", !PushRegistration.acknowledges(true, 53, "device", "device", "account", 41, 41, future, now));
        check("Another installation cannot acknowledge this device", !PushRegistration.acknowledges(true, 54, "other", "device", "account", 41, 41, future, now));
        check("Another account cannot acknowledge this session", !PushRegistration.acknowledges(true, 54, "device", "device", "account", 42, 41, future, now));
        check("A server downgrade is not accepted", !PushRegistration.acknowledges(true, 54, "device", "device", "public", 0, 41, future, now));
        check("A misleading binding label is rejected", !PushRegistration.acknowledges(true, 54, "device", "device", "public", 41, 41, future, now));
        check("An expired response is not success", !PushRegistration.acknowledges(true, 54, "device", "device", "account", 41, 41, now / 1000, now));
        check("A negative server response remains pending", !PushRegistration.acknowledges(false, 54, "device", "device", "account", 41, 41, future, now));
        check("Anonymous devices can receive public notices", PushRegistration.accepts("public", "0", 0));
        check("Signed-in devices can receive public notices", PushRegistration.accepts("public", "0", 41));
        check("Legacy public notices are accepted by the audience policy", PushRegistration.accepts(null, null, 0));
        check("Private notices reach the matching account", PushRegistration.accepts("private", "41", 41));
        check("Private notices are blocked after logout", !PushRegistration.accepts("private", "41", 0));
        check("Old-account notices are blocked after account switch", !PushRegistration.accepts("private", "41", 42));
        check("Private notices need an explicit recipient", !PushRegistration.accepts("private", null, 41));
        check("Private recipient zero cannot become a broadcast", !PushRegistration.accepts("private", "0", 41));
        check("Public/private contradictory metadata is rejected", !PushRegistration.accepts("public", "41", 41));
        check("Unknown audience is rejected", !PushRegistration.accepts("everyone", "0", 41));
        check("Legacy recipient targeting still isolates accounts", PushRegistration.accepts(null, "41", 41) && !PushRegistration.accepts(null, "41", 42));
        check("Malformed recipient is rejected", !PushRegistration.accepts("private", "41x", 41));
        check("Negative recipient is rejected", !PushRegistration.accepts("private", "-41", 41));
        check("Whitespace is not an identity", !PushRegistration.accepts("private", " 41", 41));
        check("Recipient overflow fails closed", !PushRegistration.accepts("private", "9999999999999999999", 41));
        System.out.println("RESULT " + checks + " checks, 0 failures");
    }
}
