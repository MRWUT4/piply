//
//  piplyApp.swift
//  piply
//
//  Created by Ochmann, David on 19.02.26.
//

import AVFoundation
import SwiftUI

@main
struct PiplyApp: App {
    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
