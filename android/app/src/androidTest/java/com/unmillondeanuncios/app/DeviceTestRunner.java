package com.unmillondeanuncios.app;

import android.os.Bundle;
import androidx.test.runner.AndroidJUnitRunner;

/** Test Lab exercises automatic synchronization and Android's own link resolver by default. */
public final class DeviceTestRunner extends AndroidJUnitRunner {
    @Override public void onCreate(Bundle args){
        if(args==null)args=new Bundle();
        if(!args.containsKey("class")&&!args.containsKey("package")){
            String suite=Release124Test.class.getName();
            try(java.io.InputStream marker=getContext().getAssets().open("uma-lab-offline-revision.flag")){
                suite=OfflineRevisionDeviceTest.class.getName();
            }catch(java.io.IOException absent){/* Normal release verification suite. */}
            args.putString("class",suite);
        }
        super.onCreate(args);
    }
}
