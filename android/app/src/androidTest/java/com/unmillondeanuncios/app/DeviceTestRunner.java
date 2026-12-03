package com.unmillondeanuncios.app;

import android.os.Bundle;
import androidx.test.runner.AndroidJUnitRunner;

/** Test Lab exercises automatic synchronization and Android's own link resolver by default. */
public final class DeviceTestRunner extends AndroidJUnitRunner {
    @Override public void onCreate(Bundle args){
        if(args==null)args=new Bundle();
        if(!args.containsKey("class")&&!args.containsKey("package"))args.putString("class",Release124Test.class.getName());
        super.onCreate(args);
    }
}
