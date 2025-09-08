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
        
        init(parent: SelectableMapView) { self.parent = parent }
        
        @objc func handleTap(gesture: UITapGestureRecognizer) {
            guard let mapView = mapView else { return }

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

                // Remove old overlays & annotations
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

//                // Optional: zoom in for very small circles
//                let span = MKCoordinateSpan(latitudeDelta: max(0.01, displayRadius / 1000),
//                                            longitudeDelta: max(0.01, displayRadius / 1000))
//                let region = MKCoordinateRegion(center: coordinate, span: span)
//                mapView.setRegion(region, animated: true)
            }))

            mapView.window?.rootViewController?.present(alert, animated: true, completion: nil)
        }


        
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let circleOverlay = overlay as? MKCircle {
                let renderer = MKCircleRenderer(circle: circleOverlay)
                if let currentLocation = parent.currentLocation, circleOverlay.coordinate.latitude == currentLocation.latitude && circleOverlay.coordinate.longitude == currentLocation.longitude {
                    // Blue circle for device
                    renderer.fillColor = UIColor.systemBlue.withAlphaComponent(0.3)
                    renderer.strokeColor = UIColor.blue
                } else {
                    // Selected location circle
                    renderer.fillColor = UIColor.systemBlue.withAlphaComponent(0.2)
                    renderer.strokeColor = UIColor.systemBlue
                }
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
        
        let gesture = UITapGestureRecognizer(target: context.coordinator,
                                             action: #selector(Coordinator.handleTap))
        mapView.addGestureRecognizer(gesture)
        
        // Initial region
        var region: MKCoordinateRegion
        if let coordinate = selectedCoordinate {
            region = MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                )
            
            // Pin + circle
            let annotation = MKPointAnnotation()
            annotation.coordinate = coordinate
            annotation.title = "Selected"
            mapView.addAnnotation(annotation)
            
            // Use saved radius
            let radius = self.locationModel?.circleRadius ?? 500
            let circle = MKCircle(center: coordinate, radius: radius)
            mapView.addOverlay(circle)
        } else {
            if currentLocation != nil {
                //Current location of device:
                region = MKCoordinateRegion(
                    center: currentLocation!,
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                )
            } else {
                // Fallback: show default region (e.g., somewhere on earth)
                region = MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                    span: MKCoordinateSpan(latitudeDelta: 60, longitudeDelta: 60)
                )
            }
        }

        mapView.setRegion(region, animated: false)
        
        // Add current location circle if available
        if let current = currentLocation {
            let circle = MKCircle(center: current, radius: 20) // small radius for device
            mapView.addOverlay(circle)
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
        } else {
            // --- Remove old "device circle" first ---
            let deviceOverlays = uiView.overlays.filter {
                if let circle = $0 as? MKCircle {
                    return circle.radius == 20 // our device circle radius
                }
                return false
            }
            uiView.removeOverlays(deviceOverlays)

            // --- Remove old "device annotation" ---
            let deviceAnnotations = uiView.annotations.filter { $0.title == "You" }
            uiView.removeAnnotations(deviceAnnotations)

            // --- Add updated current location circle and annotation ---
            if let current = currentLocation {
                let circle = MKCircle(center: current, radius: 20)
                uiView.addOverlay(circle)

                let annotation = MKPointAnnotation()
                annotation.coordinate = current
                annotation.title = "You"
                uiView.addAnnotation(annotation)

                // Center only if not centered yet
                if let model = self.locationModel, !model.hasCenteredOnce {
                    let region = MKCoordinateRegion(center: current,
                                                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
                    uiView.setRegion(region, animated: true)
                    DispatchQueue.main.async {
                        model.hasCenteredOnce = true
                    }
                }
            }

        }
    }


}

struct ContentView: View {
    @EnvironmentObject var locationModel: LocationModel
    @StateObject var locationManager = LocationManager() // track device location
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var shouldClear = false
    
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
        
        let circleRadius = locationModel.circleRadius // dynamic
        
        if distance <= circleRadius {
            alertMessage = "Device is inside the circle (Not Restricted)"
        } else {
            alertMessage = "Device is outside the circle (Restricted Access)"
        }
        
        showingAlert = true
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
