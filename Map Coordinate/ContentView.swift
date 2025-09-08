//
//  ContentView.swift
//  Map Coordinate
//
//  Created by Aland Kawa Ali on 08/09/2025.
//

import SwiftUI
import MapKit

struct SelectableMapView: UIViewRepresentable {
    @Binding var selectedCoordinate: CLLocationCoordinate2D?
    @Binding var showingAlert: Bool
    @Binding var alertMessage: String
    @Binding var shouldClear: Bool
    var currentLocation: CLLocationCoordinate2D?
    var locationModel: LocationModel?

    class Coordinator: NSObject, UIGestureRecognizerDelegate, MKMapViewDelegate {
        var parent: SelectableMapView
        var mapView: MKMapView?
        var circleRadius: CLLocationDistance = 500

        // Keep last applied flag so we only re-center when it actually changes
        var lastRegionChangeID: UUID?

        init(parent: SelectableMapView) { self.parent = parent }

        // Allow tap and map gestures to work together
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }

        @objc func handleTap(gesture: UITapGestureRecognizer) {
            guard let mapView = mapView else { return }

            if gesture.state == .ended {
                let location = gesture.location(in: mapView)
                let coordinate = mapView.convert(location, toCoordinateFrom: mapView)

                if let circleCenter = parent.selectedCoordinate {
                    // Already selected, check restricted/not restricted
                    let centerLocation = CLLocation(latitude: circleCenter.latitude, longitude: circleCenter.longitude)
                    let tapLocation = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                    let distance = centerLocation.distance(from: tapLocation)

                    parent.alertMessage = distance <= circleRadius ? "Not Restricted" : "Restricted Access"
                    parent.showingAlert = true
                } else {
                    showRadiusAlert(for: coordinate)
                }
            }
        }

        func showRadiusAlert(for coordinate: CLLocationCoordinate2D) {
            guard let mapView = mapView else { return }

            let alert = UIAlertController(title: "Enter Circle Radius",
                                          message: nil,
                                          preferredStyle: .alert)
            alert.addTextField { textField in
                textField.placeholder = "10"
                textField.keyboardType = .numberPad
            }

            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))

            alert.addAction(UIAlertAction(title: "Add Circle", style: .default, handler: { [weak self] _ in
                guard let self = self else { return }
                let text = alert.textFields?.first?.text ?? ""
                if let radius = Double(text), radius > 0 {
                    self.circleRadius = radius
                    self.parent.locationModel?.circleRadius = radius
                } else {
                    self.circleRadius = 500
                    self.parent.locationModel?.circleRadius = 500
                }

                // Remove old overlays & annotations (selected-related only)
                mapView.removeOverlays(mapView.overlays)
                mapView.removeAnnotations(mapView.annotations)

                self.parent.selectedCoordinate = coordinate
                self.parent.alertMessage = "Selected Location"
                self.parent.showingAlert = true

                // Add pin
                let annotation = MKPointAnnotation()
                annotation.coordinate = coordinate
                annotation.title = "Selected"
                mapView.addAnnotation(annotation)

                // For display, ensure minimum visible radius (e.g., 2 meters)
                let displayRadius = max(self.circleRadius, 2)
                let circle = MKCircle(center: coordinate, radius: displayRadius)
                mapView.addOverlay(circle)
            }))

            mapView.window?.rootViewController?.present(alert, animated: true, completion: nil)
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let circleOverlay = overlay as? MKCircle {
                let renderer = MKCircleRenderer(circle: circleOverlay)
                // Use a slightly different style for selected/current if needed
                renderer.fillColor = UIColor.systemGreen.withAlphaComponent(0.2)
                renderer.strokeColor = UIColor.systemGreen
                renderer.lineWidth = 2
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        context.coordinator.mapView = mapView
        mapView.delegate = context.coordinator

        // Ensure user interactions are enabled
        mapView.isScrollEnabled = true
        mapView.isZoomEnabled = true
        mapView.isRotateEnabled = true
        mapView.isPitchEnabled = true

        // Do not show Apple's default blue dot if you want custom "You" annotation
        mapView.showsUserLocation = false

        // Tap gesture for adding/selecting
        let gesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        gesture.delegate = context.coordinator
        gesture.cancelsTouchesInView = false
        mapView.addGestureRecognizer(gesture)

        // Initial region: prefer LocationModel.region if available
        if let model = locationModel {
            mapView.setRegion(model.region, animated: false)
            context.coordinator.lastRegionChangeID = model.regionChangeID
        } else if let current = currentLocation {
            let region = MKCoordinateRegion(center: current, span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
            mapView.setRegion(region, animated: false)
        } else {
            let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 33.2232, longitude: 43.6793),
                                            span: MKCoordinateSpan(latitudeDelta: 5, longitudeDelta: 5))
            mapView.setRegion(region, animated: false)
        }

        // Add "You" annotation if current available
        if let current = currentLocation {
            let annotation = MKPointAnnotation()
            annotation.coordinate = current
            annotation.title = "You"
            mapView.addAnnotation(annotation)
        }

        // Add selected pin & circle if any
        if let selected = selectedCoordinate {
            let annotation = MKPointAnnotation()
            annotation.coordinate = selected
            annotation.title = "Selected"
            mapView.addAnnotation(annotation)

            let radius = locationModel?.circleRadius ?? 500
            mapView.addOverlay(MKCircle(center: selected, radius: radius))
        }

        return mapView
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        if shouldClear {
            uiView.removeOverlays(uiView.overlays)
            uiView.removeAnnotations(uiView.annotations)
            DispatchQueue.main.async {
                self.shouldClear = false
                self.selectedCoordinate = nil
                self.alertMessage = ""
            }
            return
        }

        // --- Only re-center when the LocationModel's regionChangeID changed ---
        if let model = locationModel {
            if context.coordinator.lastRegionChangeID != model.regionChangeID {
                uiView.setRegion(model.region, animated: true)
                context.coordinator.lastRegionChangeID = model.regionChangeID
            }
        }

        // Keep the "You" and "Selected" visuals in sync with state.
        // Remove previous "You" and "Selected" annotations and overlays and re-add them:
        let deviceAnnotations = uiView.annotations.filter { $0.title == "You" }
        uiView.removeAnnotations(deviceAnnotations)
        let selectedAnnotations = uiView.annotations.filter { $0.title == "Selected" }
        uiView.removeAnnotations(selectedAnnotations)
        uiView.removeOverlays(uiView.overlays)

        if let current = currentLocation {
            let annotation = MKPointAnnotation()
            annotation.coordinate = current
            annotation.title = "You"
            uiView.addAnnotation(annotation)
        }

        if let selected = selectedCoordinate {
            let annotation = MKPointAnnotation()
            annotation.coordinate = selected
            annotation.title = "Selected"
            uiView.addAnnotation(annotation)

            let radius = locationModel?.circleRadius ?? 500
            uiView.addOverlay(MKCircle(center: selected, radius: radius))
        }
    }
}


struct ContentView: View {
    @EnvironmentObject var locationModel: LocationModel
    @StateObject var locationManager = LocationManager() // track device location
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var shouldClear = false
    
    // MARK: - Helpers
    func testDeviceLocation() {
        guard let circleCoordinate = locationModel.selectedCoordinate else {
            alertMessage = "No location selected"
            showingAlert = true
            return
        }
        
        guard let deviceLocation = locationManager.currentLocation else {
            alertMessage = "Device location not available"
            showingAlert = true
            return
        }
        
        let circleCenter = CLLocation(latitude: circleCoordinate.latitude, longitude: circleCoordinate.longitude)
        let distance = circleCenter.distance(from: deviceLocation)
        
        let circleRadius = locationModel.circleRadius
        
        if distance <= circleRadius {
            alertMessage = "Device is inside the circle (Not Restricted)"
        } else {
            alertMessage = "Device is outside the circle (Restricted Access)"
        }
        
        showingAlert = true
    }
    
    func goToCurrentLocation() {
        if let current = locationManager.currentLocation?.coordinate {
            let newRegion = MKCoordinateRegion(
                center: current,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
            locationModel.region = newRegion
            // change the flag so the map will re-center exactly once
            locationModel.regionChangeID = UUID()
        } else {
            alertMessage = "Current location not available"
            showingAlert = true
        }
    }

    func goToSelectedLocation() {
        if let selected = locationModel.selectedCoordinate {
            let newRegion = MKCoordinateRegion(
                center: selected,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
            locationModel.region = newRegion
            locationModel.regionChangeID = UUID()
        } else {
            alertMessage = "No location selected"
            showingAlert = true
        }
    }


    
    var body: some View {
        ZStack {
            SelectableMapView(
                selectedCoordinate: $locationModel.selectedCoordinate,
                showingAlert: $showingAlert,
                alertMessage: $alertMessage,
                shouldClear: $shouldClear,
                currentLocation: locationManager.currentLocation?.coordinate,
                locationModel: locationModel
            )
            .ignoresSafeArea()
            .onChange(of: locationManager.currentLocation) { oldValue, newValue in
                if let coordinate = newValue?.coordinate {
                    print("Updated device location: \(coordinate.latitude), \(coordinate.longitude)")
                }
            }
            
            VStack {
                Spacer()
                
                if locationModel.selectedCoordinate != nil {
                    Button(action: { shouldClear = true }) {
                        Text("Deselect Location")
                            .font(.headline)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.8))
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal)
                }
                
                Button(action: testDeviceLocation) {
                    Text("Test Location")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.green)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                
                // 👇 New Buttons
                Button(action: goToCurrentLocation) {
                    Text("Go to Current Location")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                
                Button(action: goToSelectedLocation) {
                    Text("Go to Selected Location")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.purple)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
            }
        }
        .alert(isPresented: $showingAlert) {
            Alert(
                title: Text(alertMessage),
                message: locationModel.selectedCoordinate != nil ?
                    Text("Latitude: \(locationModel.selectedCoordinate!.latitude)\nLongitude: \(locationModel.selectedCoordinate!.longitude)") : nil,
                dismissButton: .default(Text("OK"))
            )
        }
    }
}






#Preview {
    ContentView()
}
