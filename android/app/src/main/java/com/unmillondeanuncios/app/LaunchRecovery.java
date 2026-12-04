package com.unmillondeanuncios.app;

/** A startup request may recover only while the user has not started using the saved page. */
final class LaunchRecovery {
    private String target;
    private boolean loading;
    private int retries;

    void await(String url, boolean inFlight) {
        target=url;
        loading=inFlight;
        retries=0;
    }
    String target() { return target; }
    boolean pending() { return target!=null; }
    boolean loading() { return loading; }
    boolean canReveal(boolean active, boolean online) { return pending()&&active&&online; }
    void failed() { loading=false; }
    boolean beginRetry(boolean active, boolean online) {
        if(!canReveal(active,online)||loading||retries>=2)return false;
        loading=true;
        retries++;
        return true;
    }
    void cancel() {
        target=null;
        loading=false;
        retries=0;
    }
}
