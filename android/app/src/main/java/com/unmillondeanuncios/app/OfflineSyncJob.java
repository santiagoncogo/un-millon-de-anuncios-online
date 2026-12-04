package com.unmillondeanuncios.app;

import android.app.job.*;
import android.content.ComponentName;
import android.content.Context;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import android.os.Handler;
import android.os.Looper;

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
    private final Handler main = new Handler(Looper.getMainLooper());
    private Future<?> running;
    private long generation;

    @Override public boolean onStartJob(JobParameters params){
        long request = ++generation;
        running = worker.submit(()->{
            boolean retry = false;
            Avisos.retry(this);
            try {
                new AccountStore(this).sync();
            } catch (Exception unavailable) {
                retry = true;
            }
            try {
                if(Thread.currentThread().isInterrupted())return;
                String language = getSharedPreferences("MainActivity", MODE_PRIVATE).getString("language", "es");
                new SectionCache(this).sync(language, false);
            } catch (Exception unavailable) {
                retry = true;
            }
            boolean needsRetry = retry;
            main.post(()->{
                if(generation != request)return;
                running = null;
                jobFinished(params, needsRetry);
            });
        });
        return true;
    }

    private void cancelRun(){
        generation++;
        if(running != null)running.cancel(true);
        running = null;
    }
    @Override public boolean onStopJob(JobParameters params){
        cancelRun();
        return true;
    }
    @Override public void onDestroy(){
        cancelRun();
        worker.shutdownNow();
        super.onDestroy();
    }
}
