package com.unmillondeanuncios.app;

import android.os.Bundle;
import androidx.test.runner.AndroidJUnitRunner;

/** A Test Lab upload targets the device-delivery scenario unless the operator selects another class. */
public final class DeviceTestRunner extends AndroidJUnitRunner {
    @Override public void onCreate(Bundle args){
        if(args==null)args=new Bundle();
        if(!args.containsKey("class")&&!args.containsKey("package"))args.putString("class",PhysicalPushTest.class.getName());
        super.onCreate(args);
    }
}
