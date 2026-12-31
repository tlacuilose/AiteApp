//
//  GoalGarden.swift
//  Aite
//
//  Created by Jose Tlacuilo on 16/12/26.
//

import CanopyKit
import SwiftUI

extension EnvironmentValues {
    @Entry var goalGarden = GardenCollection([])
}

struct GoalGarden: View {
    let viewport: GardenViewport
    @Binding var showingGuide: Bool
    @State private var plot = 0
    @Environment(\.goalGarden) private var collection

    var body: some View {
        GeometryReader { proxy in
            GardenPager(collection.garden, pageLabel: Text("Garden"), viewport: viewport, selection: $plot)
                .overlay { GardenBlend() }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("goalGarden")
                .onChange(of: collection.garden.plotCount) { _, count in
                    plot = min(plot, count - 1)
                }
                .sheet(isPresented: $showingGuide) {
                    NavigationStack {
                        GardenGuideView(collection.garden, size: proxy.size, viewport: viewport, plot: $plot)
                            .navigationTitle("Garden guide")
                            #if os(iOS)
                            .navigationBarTitleDisplayMode(.inline)
                            #endif
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingGuide = false }
                                }
                            }
                    }
                    #if os(macOS)
                    .frame(width: 500, height: 520)
                    #endif
                }
        }
    }
}
