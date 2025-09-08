//
//  LocationModel.swift
//  Map Coordinate
//
//  Created by Aland Kawa Ali on 08/09/2025.
//

import Foundation
import MapKit

class LocationModel: ObservableObject {
    @Published var selectedCoordinate: CLLocationCoordinate2D?
    @Published var circleRadius: CLLocationDistance = 500
    @Published var hasCenteredOnce: Bool = false

    // Region shown by the map (default to Iraq)
    @Published var region: MKCoordinateRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 33.2232, longitude: 43.6793),
        span: MKCoordinateSpan(latitudeDelta: 5, longitudeDelta: 5)
    )

    // Simple "flag" to tell the map: apply the region now.
    // We change this value whenever the user presses Go to Current / Selected.
    @Published var regionChangeID: UUID = UUID()
}
