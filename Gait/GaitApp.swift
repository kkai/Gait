//
//  GaitApp.swift
//  Gait
//
//  Created by kai on 17.09.25.
//

import SwiftUI

@main
struct GaitApp: App {

    init() {
        // 3.1 kept the goal in the app's own defaults, which the widgets
        // cannot read.
        SharedStore.migrateGoal()
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-GaitShowGallery") {
                DesignGalleryView()
            } else {
                root
            }
            #else
            root
            #endif
        }
    }

    /// Which app this binary is. The design system carries the free/Pro
    /// distinction in the environment instead, so this stays the only place the
    /// two apps genuinely diverge.
    @ViewBuilder
    private var root: some View {
        #if GAITPRO
        GaitProRootView()
        #else
        ContentView()
        #endif
    }
}
