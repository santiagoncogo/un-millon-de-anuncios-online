package com.unmillondeanuncios.app;

/** Session access policy, independent of Android storage and network services. No account data is deleted here. */
final class IdentityPolicy {
    static final class Ticket {
        final String cookie;
        final long generation;
        Ticket(String cookie,long generation){this.cookie=cookie;this.generation=generation;}
    }
    String observed,verifiedCookie,scope,logoutCookie;
    long userId,generation;
    IdentityPolicy(String observed,String verifiedCookie,String scope,long userId,long generation,String logoutCookie){
        this.observed=observed;this.verifiedCookie=verifiedCookie;this.scope=scope;this.userId=userId;
        this.generation=generation;this.logoutCookie=logoutCookie;
    }
    private void lock(){verifiedCookie="";scope="";userId=0;generation++;}
    boolean observe(String cookie){
        if(observed.equals(cookie))return false;
        observed=cookie;lock();
        if(!logoutCookie.equals(cookie))logoutCookie="";
        return true;
    }
    String access(String cookie){
        observe(cookie);
        return !cookie.isEmpty()&&cookie.equals(verifiedCookie)&&userId>0?scope:"";
    }
    Ticket begin(String cookie){
        observe(cookie);
        return cookie.isEmpty()||cookie.equals(logoutCookie)?null:new Ticket(cookie,generation);
    }
    boolean accepts(Ticket ticket,String cookie){
        observe(cookie);
        return ticket!=null&&!cookie.isEmpty()&&!cookie.equals(logoutCookie)
            &&cookie.equals(ticket.cookie)&&generation==ticket.generation;
    }
    boolean bind(Ticket ticket,String cookie,long user,String owner){
        if(!accepts(ticket,cookie)||user<1||owner.isEmpty())return false;
        if(userId>0&&(userId!=user||!scope.equals(owner)))lock();
        verifiedCookie=cookie;scope=owner;userId=user;return true;
    }
    boolean reject(Ticket ticket,String cookie){
        if(!accepts(ticket,cookie))return false;
        lock();return true;
    }
    void logout(String cookie){observe(cookie);lock();logoutCookie=cookie;}
}
