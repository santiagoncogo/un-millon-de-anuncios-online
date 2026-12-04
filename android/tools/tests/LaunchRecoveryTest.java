package com.unmillondeanuncios.app;

/** Plain JVM regression tests; no Android services or credentials are used. */
public final class LaunchRecoveryTest {
    private static int checks;
    private static void check(boolean condition,String message){
        checks++;
        if(!condition)throw new AssertionError(message);
    }
    public static void main(String[] args){
        LaunchRecovery state=new LaunchRecovery();
        String home="https://unmillondeanuncios.online/";
        state.await(home,true);
        check(home.equals(state.target()),"A slow request keeps its target");
        check(state.canReveal(true,true),"Its completed page may replace the untouched saved page");
        check(!state.beginRetry(true,true),"Do not restart a request that is still loading");
        check(!state.canReveal(false,true),"Do not switch pages while paused");
        state.failed();
        check(state.beginRetry(true,true),"An actual failure may retry");
        state.failed();
        check(state.beginRetry(true,true),"A second retry is allowed");
        state.failed();
        check(!state.beginRetry(true,true),"A broken server must not cause a retry loop");
        state.cancel();
        check(!state.pending()&&!state.canReveal(true,true),"User interaction cancels automatic navigation");
        check(!state.beginRetry(true,true),"An old completion cannot resume after cancellation");

        state.await(home,false);
        check(!state.beginRetry(true,false),"An offline launch waits for connectivity");
        check(!state.beginRetry(false,true),"A background activity waits until resumed");
        check(state.beginRetry(true,true),"Connectivity recovery starts the request once");
        check(!state.beginRetry(true,true),"Repeated network callbacks do not duplicate the request");
        state.cancel();
        check(!state.loading()&&state.target()==null,"Cancellation clears the in-flight state");
        state.await(home,false);
        check(state.beginRetry(true,true),"A new startup has its own retry budget");
        System.out.println("LaunchRecovery: "+checks+" behavioral checks passed");
    }
}
