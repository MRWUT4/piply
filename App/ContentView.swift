//
//  ContentView.swift
//  piply
//
//  Created by Ochmann, David on 19.02.26.
//

import SwiftUI
import Photos

struct ContentView: View {
    @State private var manager = PhotoLibraryManager()

    var body: some View {
        Group {
            switch manager.authorizationStatus {
            case .authorized, .limited:
                VideoTimelineView(groups: manager.videoGroups)
            case .denied, .restricted:
                deniedView
            default:
                requestAccessView
            }
        }
    }

    private var requestAccessView: some View {
        ContentUnavailableView {
            Label("Photos Access", systemImage: "photo.on.rectangle")
        } description: {
            Text("Piply needs access to your Photos library to display your videos.")
        } actions: {
            Button("Allow Access") {
                Task { await manager.requestAuthorization() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var deniedView: some View {
        ContentUnavailableView {
            Label("Access Denied", systemImage: "lock.fill")
        } description: {
            Text("Open Settings to grant Photos access.")
        } actions: {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

#Preview {
    ContentView()
}
