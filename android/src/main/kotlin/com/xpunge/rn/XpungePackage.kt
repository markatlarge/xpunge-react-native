package com.xpunge.rn

import com.facebook.react.ReactPackage
import com.facebook.react.bridge.ReactApplicationContext

class XpungePackage : ReactPackage {
    override fun createNativeModules(reactContext: ReactApplicationContext) =
        listOf(XpungeModule(reactContext))

    override fun createViewManagers(reactContext: ReactApplicationContext) =
        emptyList<com.facebook.react.uimanager.ViewManager<*, *>>()
}
