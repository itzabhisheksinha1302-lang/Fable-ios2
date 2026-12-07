import SwiftUI
import UIKit
import SceneKit

/// True hardware-accelerated 3D SceneKit renderer for all 9 FABLE mascots across 15 animated activities,
/// featuring real-time dynamic shadows (`shadowOnly` floor + spot shadow map) and
/// ultra-realistic procedural plush fur (multi-tone fiber diffuse, normal map, and velvet rim-sheen).
struct Mascot3DView: UIViewRepresentable {
    let mascot: FableMascotProfile
    let verb: MascotVerb

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView(frame: .zero)
        scnView.backgroundColor = .clear
        scnView.allowsCameraControl = true
        scnView.autoenablesDefaultLighting = false
        scnView.antialiasingMode = .multisampling2X
        scnView.scene = buildScene(for: mascot, verb: verb)
        return scnView
    }

    func updateUIView(_ scnView: SCNView, context: Context) {
        if context.coordinator.lastMascotId != mascot.id || context.coordinator.lastVerb != verb {
            context.coordinator.lastMascotId = mascot.id
            context.coordinator.lastVerb = verb
            scnView.scene = buildScene(for: mascot, verb: verb)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(lastMascotId: mascot.id, lastVerb: verb)
    }

    final class Coordinator {
        var lastMascotId: String
        var lastVerb: MascotVerb
        init(lastMascotId: String, lastVerb: MascotVerb) {
            self.lastMascotId = lastMascotId
            self.lastVerb = lastVerb
        }
    }

    // MARK: - 3D Scene Construction

    private func buildScene(for mascot: FableMascotProfile, verb: MascotVerb) -> SCNScene {
        let scene = SCNScene()

        // Camera
        let camNode = SCNNode()
        camNode.camera = SCNCamera()
        camNode.camera?.fieldOfView = 38
        camNode.position = SCNVector3(0, 0.28, 4.35)
        camNode.look(at: SCNVector3(0, -0.05, 0))
        scene.rootNode.addChildNode(camNode)

        // Real-Time Shadow-Casting Key Spot Light
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .spot
        keyLight.light?.intensity = 1350
        keyLight.light?.spotInnerAngle = 35
        keyLight.light?.spotOuterAngle = 75
        keyLight.light?.castsShadow = true
        keyLight.light?.shadowMode = .deferred
        keyLight.light?.shadowRadius = 7.5
        keyLight.light?.shadowSampleCount = 8
        keyLight.light?.shadowMapSize = CGSize(width: 1024, height: 1024)
        keyLight.light?.shadowColor = UIColor.black.withAlphaComponent(0.30)
        keyLight.position = SCNVector3(1.8, 4.2, 3.6)
        keyLight.look(at: SCNVector3(0, -0.2, 0))
        scene.rootNode.addChildNode(keyLight)

        // Cool Studio Rim Backlight for plush fur halo
        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .omni
        rimLight.light?.intensity = 650
        rimLight.light?.color = UIColor(red: 0.85, green: 0.93, blue: 1.0, alpha: 1)
        rimLight.position = SCNVector3(-2.6, 2.0, -2.5)
        scene.rootNode.addChildNode(rimLight)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 480
        ambient.light?.color = UIColor(white: 0.96, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        // Real-time Shadow-Catcher Floor (transparent except where real-time shadow falls)
        let floorGeo = SCNPlane(width: 8.0, height: 8.0)
        let floorMat = SCNMaterial()
        floorMat.lightingModel = .shadowOnly
        floorMat.diffuse.contents = UIColor.clear
        floorGeo.materials = [floorMat]
        let floorNode = SCNNode(geometry: floorGeo)
        floorNode.eulerAngles.x = -.pi / 2
        floorNode.position = SCNVector3(0, -1.04, 0)
        scene.rootNode.addChildNode(floorNode)

        // Mascot Root Rig
        let rig = SCNNode()
        scene.rootNode.addChildNode(rig)

        let uiColor = UIColor(mascot.primaryColor)
        let (diffuseFur, normalFur) = Self.generatePlushFurTextures(baseColor: uiColor)

        let plushMat = SCNMaterial()
        plushMat.lightingModel = .physicallyBased
        plushMat.diffuse.contents = diffuseFur
        plushMat.normal.contents = normalFur
        plushMat.normal.intensity = 1.65
        plushMat.roughness.contents = 0.92
        plushMat.metalness.contents = 0.0
        plushMat.shaderModifiers = [
            .fragment: """
            float rim = 1.0 - max(dot(normalize(_surface.normal), normalize(_surface.view)), 0.0);
            float furHalo = pow(rim, 2.2) * 0.34;
            _output.color.rgb += vec3(furHalo);
            """
        ]

        // Soft Outer Fur Fuzz Shell
        let fuzzShellMat = SCNMaterial()
        fuzzShellMat.lightingModel = .physicallyBased
        fuzzShellMat.diffuse.contents = diffuseFur
        fuzzShellMat.normal.contents = normalFur
        fuzzShellMat.normal.intensity = 2.0
        fuzzShellMat.roughness.contents = 1.0
        fuzzShellMat.transparency = 0.24
        fuzzShellMat.isDoubleSided = true

        // 3D Sculpted Body based on mascot shape
        let bodyNode = makeBodyNode(for: mascot, material: plushMat)
        bodyNode.castsShadow = true
        rig.addChildNode(bodyNode)

        let fuzzNode = makeBodyNode(for: mascot, material: fuzzShellMat)
        fuzzNode.scale = SCNVector3(bodyNode.scale.x * 1.032, bodyNode.scale.y * 1.032, bodyNode.scale.z * 1.032)
        fuzzNode.castsShadow = false
        rig.addChildNode(fuzzNode)

        // Glossy 3D Eyes
        addEyes(to: rig, mascot: mascot, verb: verb)

        // 3D Signature Accessories
        addAccessory(to: rig, mascot: mascot)

        // 3D Activity Props & Motion for all 15 Verbs
        applyActivity(verb, to: rig, scene: scene, accentColor: uiColor)

        return scene
    }

    private func makeBodyNode(for mascot: FableMascotProfile, material: SCNMaterial) -> SCNNode {
        switch mascot.accessory {
        case .cloud:
            return buildCloudBody(material: material)
        case .glasses:
            let cone = SCNCone(topRadius: 0.28, bottomRadius: 0.92, height: 1.55)
            cone.radialSegmentCount = 48
            cone.materials = [material]
            return SCNNode(geometry: cone)
        case .sunglasses:
            return buildHeartBody(material: material)
        default:
            let sphere = SCNSphere(radius: 0.88)
            sphere.segmentCount = 56
            sphere.materials = [material]
            let node = SCNNode(geometry: sphere)
            node.scale = SCNVector3(1.06, 0.96, 0.96)
            return node
        }
    }

    private func buildCloudBody(material: SCNMaterial) -> SCNNode {
        let group = SCNNode()
        let offsets: [(Float, Float, Float, CGFloat)] = [
            (0, 0, 0, 0.72),
            (-0.55, 0.15, 0, 0.50),
            (0.55, 0.15, 0, 0.50),
            (0, 0.52, 0, 0.48),
            (-0.42, -0.36, 0, 0.46),
            (0.42, -0.36, 0, 0.46)
        ]
        for (x, y, z, r) in offsets {
            let s = SCNSphere(radius: r)
            s.segmentCount = 40
            s.materials = [material]
            let n = SCNNode(geometry: s)
            n.position = SCNVector3(x, y, z)
            n.castsShadow = true
            group.addChildNode(n)
        }
        return group
    }

    private func buildHeartBody(material: SCNMaterial) -> SCNNode {
        let group = SCNNode()
        let left = SCNSphere(radius: 0.62)
        left.segmentCount = 40
        left.materials = [material]
        let ln = SCNNode(geometry: left)
        ln.position = SCNVector3(-0.34, 0.22, 0)
        ln.castsShadow = true
        group.addChildNode(ln)

        let right = SCNSphere(radius: 0.62)
        right.segmentCount = 40
        right.materials = [material]
        let rn = SCNNode(geometry: right)
        rn.position = SCNVector3(0.34, 0.22, 0)
        rn.castsShadow = true
        group.addChildNode(rn)

        let base = SCNCone(topRadius: 0.72, bottomRadius: 0.12, height: 0.95)
        base.radialSegmentCount = 40
        base.materials = [material]
        let bn = SCNNode(geometry: base)
        bn.position = SCNVector3(0, -0.28, 0)
        bn.castsShadow = true
        group.addChildNode(bn)
        return group
    }

    private func addEyes(to rig: SCNNode, mascot: FableMascotProfile, verb: MascotVerb) {
        let eyeMat = SCNMaterial()
        eyeMat.diffuse.contents = UIColor.black
        eyeMat.specular.contents = UIColor.white
        eyeMat.shininess = 0.95

        if mascot.accessory == .frogEyes {
            let whiteMat = SCNMaterial()
            whiteMat.diffuse.contents = UIColor.white
            for x in [-0.36, 0.36] as [Float] {
                let outer = SCNNode(geometry: SCNSphere(radius: 0.22))
                outer.geometry?.materials = [whiteMat]
                outer.position = SCNVector3(x, 0.82, 0.22)
                outer.castsShadow = true
                rig.addChildNode(outer)

                let pupil = SCNNode(geometry: SCNSphere(radius: 0.12))
                pupil.geometry?.materials = [eyeMat]
                pupil.position = SCNVector3(x, 0.82, 0.38)
                rig.addChildNode(pupil)
            }
            return
        }

        let zPos: Float = mascot.accessory == .cloud ? 0.72 : 0.85
        for (idx, x) in [-0.24, 0.24].enumerated() {
            if (mascot.accessory == .wink || verb == .peeking) && idx == 0 {
                let wink = SCNCapsule(capRadius: 0.04, height: 0.22)
                wink.materials = [eyeMat]
                let wn = SCNNode(geometry: wink)
                wn.eulerAngles.z = .pi / 2
                wn.position = SCNVector3(Float(x), 0.12, zPos)
                rig.addChildNode(wn)
            } else {
                let eye = SCNSphere(radius: 0.11)
                eye.materials = [eyeMat]
                let en = SCNNode(geometry: eye)
                en.scale = SCNVector3(0.85, 1.25, 0.6)
                en.position = SCNVector3(Float(x), 0.12, zPos)
                rig.addChildNode(en)
            }
        }
    }

    private func addAccessory(to rig: SCNNode, mascot: FableMascotProfile) {
        let darkMat = SCNMaterial()
        darkMat.diffuse.contents = UIColor(white: 0.14, alpha: 1)
        darkMat.roughness.contents = 0.75

        switch mascot.accessory {
        case .beret:
            let beret = SCNCylinder(radius: 0.64, height: 0.22)
            beret.materials = [darkMat]
            let bn = SCNNode(geometry: beret)
            bn.position = SCNVector3(-0.08, 0.84, 0)
            bn.eulerAngles.z = 0.18
            bn.castsShadow = true
            rig.addChildNode(bn)
        case .cap:
            let capMat = SCNMaterial()
            capMat.diffuse.contents = UIColor(red: 0.08, green: 0.45, blue: 0.88, alpha: 1)
            let cap = SCNSphere(radius: 0.56)
            cap.materials = [capMat]
            let cn = SCNNode(geometry: cap)
            cn.scale = SCNVector3(1.1, 0.65, 1.1)
            cn.position = SCNVector3(0, 0.66, 0)
            cn.castsShadow = true
            rig.addChildNode(cn)
        case .bunnyBow:
            let pinkMat = SCNMaterial()
            pinkMat.diffuse.contents = UIColor(red: 0.96, green: 0.35, blue: 0.65, alpha: 1)
            for x in [-0.26, 0.26] as [Float] {
                let ear = SCNCapsule(capRadius: 0.16, height: 0.68)
                ear.materials = [pinkMat]
                let en = SCNNode(geometry: ear)
                en.position = SCNVector3(x, 0.96, 0)
                en.castsShadow = true
                rig.addChildNode(en)
            }
        case .glasses, .sunglasses:
            for x in [-0.26, 0.26] as [Float] {
                let frame = SCNTorus(ringRadius: 0.22, pipeRadius: 0.03)
                frame.materials = [darkMat]
                let fn = SCNNode(geometry: frame)
                fn.eulerAngles.x = .pi / 2
                fn.position = SCNVector3(x, 0.14, 0.88)
                fn.castsShadow = true
                rig.addChildNode(fn)
            }
        case .antennas:
            let purpleMat = SCNMaterial()
            purpleMat.diffuse.contents = UIColor(mascot.primaryColor)
            for x in [-0.32, 0.32] as [Float] {
                let stalk = SCNCylinder(radius: 0.06, height: 0.52)
                stalk.materials = [purpleMat]
                let sn = SCNNode(geometry: stalk)
                sn.position = SCNVector3(x, 0.95, 0)
                sn.castsShadow = true
                rig.addChildNode(sn)
            }
        default:
            break
        }
    }

    private func applyActivity(_ verb: MascotVerb, to rig: SCNNode, scene: SCNScene, accentColor: UIColor) {
        switch verb {
        case .dancing:
            let sway = SCNAction.sequence([
                SCNAction.group([SCNAction.rotateTo(x: 0, y: 0.3, z: 0.22, duration: 0.32), SCNAction.moveBy(x: 0, y: 0.18, z: 0, duration: 0.32)]),
                SCNAction.group([SCNAction.rotateTo(x: 0, y: -0.3, z: -0.22, duration: 0.32), SCNAction.moveBy(x: 0, y: -0.18, z: 0, duration: 0.32)])
            ])
            rig.runAction(.repeatForever(sway))

        case .playing, .cheering, .celebrating:
            let hop = SCNAction.sequence([
                SCNAction.moveBy(x: 0, y: 0.32, z: 0, duration: 0.35),
                SCNAction.moveBy(x: 0, y: -0.32, z: 0, duration: 0.35)
            ])
            rig.runAction(.repeatForever(hop))
            addOrbiting3DProps(to: scene.rootNode, color: .systemYellow, count: 4)

        case .singing:
            let bob = SCNAction.sequence([
                SCNAction.rotateTo(x: -0.1, y: 0.25, z: 0.08, duration: 0.45),
                SCNAction.rotateTo(x: 0.1, y: -0.25, z: -0.08, duration: 0.45)
            ])
            rig.runAction(.repeatForever(bob))
            addOrbiting3DProps(to: scene.rootNode, color: accentColor, count: 3)

        case .workingOut:
            let barMat = SCNMaterial()
            barMat.diffuse.contents = UIColor.darkGray
            let bar = SCNNode(geometry: SCNCylinder(radius: 0.04, height: 1.4))
            bar.geometry?.materials = [barMat]
            bar.eulerAngles.z = .pi / 2
            bar.position = SCNVector3(0, 1.05, 0.35)
            bar.castsShadow = true
            for x in [-0.62, 0.62] as [Float] {
                let plate = SCNNode(geometry: SCNCylinder(radius: 0.20, height: 0.12))
                plate.geometry?.materials = [barMat]
                plate.position = SCNVector3(0, x, 0)
                plate.castsShadow = true
                bar.addChildNode(plate)
            }
            rig.addChildNode(bar)
            let lift = SCNAction.sequence([
                SCNAction.moveBy(x: 0, y: 0.35, z: 0, duration: 0.45),
                SCNAction.moveBy(x: 0, y: -0.35, z: 0, duration: 0.45)
            ])
            bar.runAction(.repeatForever(lift))

        case .reading:
            let bookMat = SCNMaterial()
            bookMat.diffuse.contents = UIColor.systemTeal
            let book = SCNNode(geometry: SCNBox(width: 0.85, height: 0.55, length: 0.10, chamferRadius: 0.04))
            book.geometry?.materials = [bookMat]
            book.position = SCNVector3(0, -0.38, 0.95)
            book.eulerAngles.x = -0.45
            book.castsShadow = true
            rig.addChildNode(book)

        case .coding:
            let lapMat = SCNMaterial()
            lapMat.diffuse.contents = UIColor(white: 0.22, alpha: 1)
            let screen = SCNNode(geometry: SCNBox(width: 0.95, height: 0.58, length: 0.05, chamferRadius: 0.04))
            screen.geometry?.materials = [lapMat]
            screen.position = SCNVector3(0, -0.35, 0.98)
            screen.castsShadow = true
            rig.addChildNode(screen)

        case .drawing:
            let brushMat = SCNMaterial()
            brushMat.diffuse.contents = UIColor.systemOrange
            let brush = SCNNode(geometry: SCNCylinder(radius: 0.05, height: 0.95))
            brush.geometry?.materials = [brushMat]
            brush.position = SCNVector3(0.85, 0.1, 0.65)
            brush.eulerAngles.z = -0.45
            brush.castsShadow = true
            rig.addChildNode(brush)
            let stroke = SCNAction.sequence([
                SCNAction.moveBy(x: 0.15, y: 0.15, z: 0, duration: 0.35),
                SCNAction.moveBy(x: -0.15, y: -0.15, z: 0, duration: 0.35)
            ])
            brush.runAction(.repeatForever(stroke))

        case .loving:
            addOrbiting3DProps(to: scene.rootNode, color: .systemPink, count: 4)
            let sway = SCNAction.sequence([
                SCNAction.rotateTo(x: 0, y: 0.15, z: 0.12, duration: 0.6),
                SCNAction.rotateTo(x: 0, y: -0.15, z: -0.12, duration: 0.6)
            ])
            rig.runAction(.repeatForever(sway))

        case .firedUp:
            addOrbiting3DProps(to: scene.rootNode, color: .systemOrange, count: 5)
            let shake = SCNAction.sequence([
                SCNAction.moveBy(x: 0.08, y: 0.08, z: 0, duration: 0.12),
                SCNAction.moveBy(x: -0.16, y: -0.08, z: 0, duration: 0.12),
                SCNAction.moveBy(x: 0.08, y: 0, z: 0, duration: 0.12)
            ])
            rig.runAction(.repeatForever(shake))

        case .crying:
            addOrbiting3DProps(to: scene.rootNode, color: .systemCyan, count: 2)
            let droop = SCNAction.sequence([
                SCNAction.moveBy(x: 0, y: -0.08, z: 0, duration: 0.7),
                SCNAction.moveBy(x: 0, y: 0.08, z: 0, duration: 0.7)
            ])
            rig.runAction(.repeatForever(droop))

        default:
            let idle = SCNAction.sequence([
                SCNAction.rotateTo(x: 0, y: 0.28, z: 0, duration: 1.6),
                SCNAction.rotateTo(x: 0, y: -0.28, z: 0, duration: 1.6)
            ])
            rig.runAction(.repeatForever(idle))
        }
    }

    private func addOrbiting3DProps(to root: SCNNode, color: UIColor, count: Int) {
        let orbitNode = SCNNode()
        let mat = SCNMaterial()
        mat.diffuse.contents = color
        mat.emission.contents = color.withAlphaComponent(0.35)

        for i in 0..<count {
            let angle = (Float(i) / Float(count)) * .pi * 2
            let prop = SCNNode(geometry: SCNSphere(radius: 0.11))
            prop.geometry?.materials = [mat]
            prop.position = SCNVector3(cos(angle) * 1.25, sin(angle) * 0.6 + 0.35, sin(angle) * 0.9)
            prop.castsShadow = true
            orbitNode.addChildNode(prop)
        }
        root.addChildNode(orbitNode)
        orbitNode.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 3.8)))
    }

    // MARK: - Procedural Ultra-Realistic Plush Fur Textures

    private static func generatePlushFurTextures(baseColor: UIColor) -> (diffuse: UIImage, normal: UIImage) {
        let size = CGSize(width: 256, height: 256)
        var r: CGFloat = 0.5, g: CGFloat = 0.5, b: CGFloat = 0.5, a: CGFloat = 1
        baseColor.getRed(&r, green: &g, blue: &b, alpha: &a)

        let diffuse = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: max(0, r * 0.85), green: max(0, g * 0.85), blue: max(0, b * 0.85), alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            for i in 0..<2400 {
                let x = CGFloat((i * 73) % 256)
                let y = CGFloat((i * 137) % 256)
                let len = CGFloat(5 + (i % 6))
                let angle = CGFloat((i % 9) - 4) * 0.08
                let bright = (i % 3 == 0) ? 1.16 : 0.94
                let strandColor = UIColor(
                    red: min(1, r * bright),
                    green: min(1, g * bright),
                    blue: min(1, b * bright),
                    alpha: 0.72
                )
                cg.setStrokeColor(strandColor.cgColor)
                cg.setLineWidth(1.2)
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x + sin(angle) * len, y: y + cos(angle) * len))
                cg.strokePath()
            }
        }

        let normal = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.5, green: 0.5, blue: 1.0, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            for i in 0..<2400 {
                let x = CGFloat((i * 73) % 256)
                let y = CGFloat((i * 137) % 256)
                let nx = 0.35 + CGFloat(i % 5) * 0.08
                let ny = 0.35 + CGFloat((i * 3) % 5) * 0.08
                cg.setStrokeColor(UIColor(red: nx, green: ny, blue: 0.92, alpha: 0.85).cgColor)
                cg.setLineWidth(1.4)
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x + 2, y: y + 6))
                cg.strokePath()
            }
        }

        return (diffuse, normal)
    }
}
