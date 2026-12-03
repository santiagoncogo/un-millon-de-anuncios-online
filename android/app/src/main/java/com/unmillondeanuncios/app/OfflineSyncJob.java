package com.unmillondeanuncios.app;

import android.app.job.*;
import android.content.ComponentName;
import android.content.Context;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class OfflineSyncJob extends JobService {
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    static void schedule(Context ctx,boolean wifi){
        JobScheduler scheduler=ctx.getSystemService(JobScheduler.class);
        int id=12006,network=wifi?JobInfo.NETWORK_TYPE_UNMETERED:JobInfo.NETWORK_TYPE_ANY;
        JobInfo old=scheduler.getPendingJob(id);
        if(old!=null&&old.getNetworkType()==network)return;
        scheduler.schedule(new JobInfo.Builder(id,new ComponentName(ctx,OfflineSyncJob.class))
            .setPeriodic(6*3600000L).setPersisted(true).setRequiredNetworkType(network).build());
    }
    @Override public boolean onStartJob(JobParameters params){
        worker.execute(()->{
            try{
                new AccountStore(this).sync();
            }catch(Exception ignored){}
            try{
                String lang=getSharedPreferences("MainActivity",MODE_PRIVATE).getString("language","es");
                new SectionCache(this).sync(lang,false);
            }catch(Exception ignored){}finally{jobFinished(params,false);}
        });return true;
    }
    @Override public boolean onStopJob(JobParameters params){worker.shutdownNow();return true;}
    @Override public void onDestroy(){worker.shutdownNow();super.onDestroy();}
}
