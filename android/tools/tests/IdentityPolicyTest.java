package com.unmillondeanuncios.app;

/** Runs the production identity policy on a plain JVM, without accounts or Android services. */
public final class IdentityPolicyTest{
    private static int checks;
    private static void check(boolean value,String reason){checks++;if(!value)throw new AssertionError(reason);}
    private static IdentityPolicy fresh(){return new IdentityPolicy("","","",0,0,"");}
    public static void main(String[] args){
        IdentityPolicy p=fresh();
        check(p.access("").isEmpty(),"A fresh offline installation has no private identity");
        check(p.begin("")==null,"An absent cookie cannot start identity verification");
        IdentityPolicy.Ticket first=p.begin("cookie-a");
        check(p.access("cookie-a").isEmpty(),"A cookie alone never unlocks a record");
        check(p.bind(first,"cookie-a",101,"encrypted-a"),"Server verification binds the account record");
        check("encrypted-a".equals(p.access("cookie-a")),"The unchanged verified session can work offline");
        long firstGeneration=p.generation;

        check(p.access("renewed-a").isEmpty(),"Renewing a cookie locks access until the account is verified");
        check(p.userId==0&&p.scope.isEmpty(),"The locked policy exposes neither the old identity nor its record");
        check(!p.bind(first,"renewed-a",101,"encrypted-a"),"A response for the previous cookie cannot unlock its record");
        IdentityPolicy.Ticket renewed=p.begin("renewed-a");
        check(p.bind(renewed,"renewed-a",101,"encrypted-a"),"The same verified account can reuse the same encrypted record");
        check(p.generation>firstGeneration,"An old editor has a different access generation");
        check(!p.reject(first,"renewed-a"),"A late authentication error cannot invalidate the renewed session");
        check("encrypted-a".equals(p.access("renewed-a")),"The new binding survives an old response");

        IdentityPolicy.Ticket inflight=p.begin("renewed-a");
        check(p.access("cookie-b").isEmpty(),"Switching accounts blocks A before B's response arrives");
        check(!p.bind(inflight,"cookie-b",101,"encrypted-a"),"A response from A is rejected after switching to B");
        IdentityPolicy.Ticket b=p.begin("cookie-b");
        check(p.bind(b,"cookie-b",202,"encrypted-b"),"B obtains only its independently selected record");
        check("encrypted-b".equals(p.access("cookie-b")),"B never inherits A's record");
        check(!p.reject(renewed,"cookie-b"),"An old response for A cannot revoke B");

        IdentityPolicy.Ticket rejected=p.begin("cookie-b");
        check(p.reject(rejected,"cookie-b"),"An authentication rejection locks the current session");
        check(p.access("cookie-b").isEmpty(),"A rejected cookie has no offline private access");
        check(p.bind(p.begin("cookie-b"),"cookie-b",202,"encrypted-b"),"Reauthentication can restore the same encrypted record");
        // A transport failure does not call reject: the account was not proved invalid.
        p.begin("cookie-b");
        check("encrypted-b".equals(p.access("cookie-b")),"A network interruption does not revoke an unchanged verified identity");

        IdentityPolicy.Ticket logoutRace=p.begin("cookie-b");
        p.logout("cookie-b");
        check(p.access("cookie-b").isEmpty(),"Explicit logout locks the existing cookie immediately");
        check(p.begin("cookie-b")==null,"Automatic retry cannot reverse explicit logout while the cookie remains");
        check(!p.bind(logoutRace,"cookie-b",202,"encrypted-b"),"A request started before logout cannot restore access");
        check(p.begin("")==null,"Cookie removal leaves private access locked");
        check(p.bind(p.begin("fresh-b"),"fresh-b",202,"encrypted-b"),"A new login can recover the encrypted record");

        IdentityPolicy restored=new IdentityPolicy(p.observed,p.verifiedCookie,p.scope,p.userId,p.generation,p.logoutCookie);
        check("encrypted-b".equals(restored.access("fresh-b")),"A persisted verified binding supports offline process restoration");
        IdentityPolicy.Ticket earlier=restored.begin("fresh-b");
        restored.observe("other");restored.observe("fresh-b");
        check(!restored.bind(earlier,"fresh-b",202,"encrypted-b"),"An observed A-B-A cookie race invalidates the original request");
        check(restored.access("fresh-b").isEmpty(),"Restoring old cookie bytes is not new verification");
        System.out.println("IdentityPolicy: "+checks+" behavioral checks passed");
    }
}
