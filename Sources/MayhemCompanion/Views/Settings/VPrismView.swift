import SwiftUI
import WebKit

/// Exact ObsidianUI `V-Prism` Three.js + Postprocessing + GLSL Shader + `prism.glb` 3D Scene
/// hosted in a native macOS Metal-backed `WKWebView` (verbatim port of obsidianui.dev/docs/v-prism).
public struct VPrismView: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        webView.loadHTMLString(Self.vPrismHTML, baseURL: URL(string: "https://www.obsidianui.dev"))
        return webView
    }

    public func updateNSView(_ nsView: WKWebView, context: Context) {}

    private static let vPrismHTML: String = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0" />
      <style>
        html, body, #container {
          margin: 0;
          padding: 0;
          width: 100%;
          height: 100%;
          overflow: hidden;
          background: #000000;
          user-select: none;
          -webkit-user-select: none;
          touch-action: none;
        }
        canvas {
          display: block;
          width: 100%;
          height: 100%;
          cursor: crosshair;
        }
      </style>
      <script type="importmap">
        {
          "imports": {
            "three": "https://esm.sh/three@0.170.0",
            "three/addons/": "https://esm.sh/three@0.170.0/examples/jsm/",
            "postprocessing": "https://esm.sh/postprocessing@6.36.4?external=three"
          }
        }
      </script>
    </head>
    <body>
      <div id="container">
        <canvas id="canvas" aria-label="Interactive glass prism with a movable light beam"></canvas>
      </div>
      <script type="module">
        import * as THREE from 'three';
        import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
        import {
          EffectComposer,
          RenderPass,
          BloomEffect,
          EffectPass,
          FXAAEffect,
        } from 'postprocessing';

        const DARK_PRESET = {
          ambientLight: 0.015,
          pointLights: 0.05,
          spotIntensity: 1.0,
          rainbowGlow: 2.5,
          bloom: 0.5,
          roughness: 0,
          ior: 1.5,
          thickness: 0.9,
          background: '#000000',
          prismTint: '#ffffff',
        };

        const vertexShader = `
          varying vec2 vUv;
          void main() {
            vUv = uv;
            vec4 modelPosition = modelMatrix * vec4(position, 1.0);
            gl_Position = projectionMatrix * viewMatrix * modelPosition;
          }
        `;

        const fragmentShader = `
          varying vec2 vUv;
          uniform float fade;
          uniform float speed;
          uniform float startRadius;
          uniform float endRadius;
          uniform float emissiveIntensity;
          uniform float time;
          uniform float ratio;
          uniform vec3 bgColor;

          vec3 physhue2rgb(float hue, float ratio) {
            return smoothstep(
              vec3(0.0), vec3(1.0),
              abs(mod(hue + vec3(0.0, 1.0, 2.0) * ratio, 1.0) * 2.0 - 1.0)
            );
          }

          vec3 iridescence(float angle, float thickness) {
            float NxV = cos(angle);
            float lum = 0.05064;
            float luma = 0.01070;
            vec3 tint = vec3(0.49639, 0.78252, 0.8723);
            float interf0 = 2.4;
            float phase0 = 1.0 / 2.8;
            float interf1 = interf0 * 4.0 / 3.0;
            float phase1 = phase0;
            float f = (1.0 - NxV) * (1.0 - NxV);
            float interf = mix(interf0, interf1, f);
            float phase = mix(phase0, phase1, f);
            float dp = (NxV - 1.0) * 0.5;

            vec3 hue = mix(
              physhue2rgb(thickness * interf0 + dp, thickness * phase0),
              physhue2rgb(thickness * interf1 + 0.1 + dp, thickness * phase1),
              f
            );
            vec3 film = hue * lum + vec3(0.9639, 0.78252, 0.18723) * luma;
            return vec3((film * 3.0 + pow(f, 12.0))) * tint;
          }

          float _saturate(float x) {
            return clamp(x, 0.0, 1.0);
          }

          vec3 _saturate(vec3 x) {
            return clamp(x, vec3(0.0), vec3(1.0));
          }

          vec3 bump3y(vec3 x, vec3 yoffset) {
            vec3 y = vec3(1.0) - x * x;
            y = _saturate(y - yoffset);
            return y;
          }

          vec3 spectral_zucconi6(float w, float t) {
            float x = _saturate((w - 400.0) / 300.0);
            const vec3 c1 = vec3(3.54585104, 2.93225262, 2.41593945);
            const vec3 x1 = vec3(0.69549072, 0.49228336, 0.27699880);
            const vec3 y1 = vec3(0.02312639, 0.15225084, 0.52607955);
            const vec3 c2 = vec3(3.90307140, 3.21182957, 3.96587128);
            const vec3 x2 = vec3(0.11748627, 0.86755042, 0.66077860);
            const vec3 y2 = vec3(0.84897130, 0.88445281, 0.73949448);
            return bump3y(c1 * (x - x1), y1) + bump3y(c2 * (x - x2), y2);
          }

          void main() {
            const vec2 vstart = vec2(0.5, 0.5);
            const vec2 vend = vec2(1.0, 0.5);
            vec2 dir = vstart - vend;
            float len = length(dir);
            float cosR = dir.y / len;
            float sinR = dir.x / len;
            vec2 uv = (
              mat2(cosR, -sinR, sinR, cosR) *
              (vUv * vec2(ratio, 1.0) - vec2(0.0, 1.0) - vstart * vec2(1.0, -1.0))
              / len
            );
            float a = atan(uv.x, uv.y) * 10.0;
            float s = uv.y * (endRadius - startRadius) + startRadius;
            float w = (uv.x / max(abs(s), 0.0001) + 0.5) * 300.0 + 400.0 + a;
            vec3 c = spectral_zucconi6(w, time);
            float l = 1.0 - smoothstep(fade, 1.0, uv.y);
            float area = uv.y < 0.0 ? 0.0 : 1.0;
            float brightness = smoothstep(0.0, 0.5, c.x + c.y + c.z);
            vec3 co = c / max(iridescence(uv.x * 0.5 * 3.14159265, 1.0 - uv.y + time / 10.0), vec3(0.0001)) / 20.0;
            vec3 col = area * co * l * brightness * emissiveIntensity;
            float intensity = col.r + col.g + col.b;

            float edge = smoothstep(0.05, 1.0, intensity);
            gl_FragColor = vec4(mix(bgColor, col, edge), 1.0);
            if (intensity < 0.05) discard;

            #include <colorspace_fragment>
          }
        `;

        function getZoomScale(w, h) {
          return Math.min(w <= 600 ? 52 : w <= 960 ? 68 : 82, h * 0.24);
        }

        function snellDeflection(angle, ior = 2.5, nAir = 1.000293) {
          return Math.asin((nAir * Math.sin(angle)) / ior) || 0;
        }

        const container = document.getElementById('container');
        const canvas = document.getElementById('canvas');
        const settings = DARK_PRESET;

        let width = Math.max(1, container.clientWidth || window.innerWidth);
        let height = Math.max(1, container.clientHeight || window.innerHeight);

        const renderer = new THREE.WebGLRenderer({
          canvas,
          antialias: false,
          powerPreference: 'high-performance',
          stencil: false,
          alpha: false,
          depth: true,
        });
        renderer.toneMapping = THREE.ACESFilmicToneMapping;
        renderer.toneMappingExposure = 1.0;
        renderer.outputColorSpace = THREE.SRGBColorSpace;
        renderer.setSize(width, height, false);
        renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));

        const scene = new THREE.Scene();
        scene.background = new THREE.Color(settings.background);

        const camera = new THREE.OrthographicCamera(
          width / -2, width / 2, height / 2, height / -2, 0.1, 1000
        );
        camera.position.set(0, 0, 100);
        camera.zoom = getZoomScale(width, height);
        camera.updateProjectionMatrix();

        const composer = new EffectComposer(renderer, {
          frameBufferType: THREE.HalfFloatType,
          multisampling: 0,
          stencilBuffer: false,
        });
        composer.addPass(new RenderPass(scene, camera));

        const bloomEffect = new BloomEffect({
          intensity: settings.bloom,
          levels: 9,
          luminanceSmoothing: 1,
          luminanceThreshold: 1,
          mipmapBlur: true,
        });
        composer.addPass(new EffectPass(camera, new FXAAEffect()));
        composer.addPass(new EffectPass(camera, bloomEffect));

        const ambientLight = new THREE.AmbientLight(0xffffff, settings.ambientLight);
        scene.add(ambientLight);

        const pointLights = [
          new THREE.PointLight(0xffffff, settings.pointLights),
          new THREE.PointLight(0xffffff, settings.pointLights),
          new THREE.PointLight(0xffffff, settings.pointLights),
        ];
        pointLights[0].position.set(10, -10, 0);
        pointLights[1].position.set(0, 10, 0);
        pointLights[2].position.set(-10, 0, 0);
        scene.add(...pointLights);

        const spotLight = new THREE.SpotLight(0xffffff, 1, 7, 1, 1);
        spotLight.position.set(0, 0, 1);
        scene.add(spotLight, spotLight.target);

        const planeGeo = new THREE.PlaneGeometry(1, 1);

        let prismMesh = null;
        let prismPhysicalMat = null;
        let rayHitProxy = null;
        let rayLineMesh = null;
        let rayGlowMesh = null;
        let rayDarkMat = null;

        const rainbowMaterial = new THREE.ShaderMaterial({
          vertexShader,
          fragmentShader,
          toneMapped: false,
          uniforms: {
            time: { value: 0 },
            speed: { value: 1 },
            fade: { value: 0 },
            startRadius: { value: 0 },
            endRadius: { value: 0.5 },
            emissiveIntensity: { value: 0 },
            ratio: { value: 1 },
            bgColor: { value: new THREE.Color(settings.background) },
          },
        });

        const rainbowMesh = new THREE.Mesh(planeGeo, rainbowMaterial);
        rainbowMesh.position.set(0, 0, 0);
        scene.add(rainbowMesh);

        function updateRainbowScale() {
          const z = getZoomScale(width, height);
          const hyp = Math.hypot(width / z, height / z) + 1.5;
          rainbowMesh.scale.set(hyp, hyp, 1);
        }
        updateRainbowScale();

        const textureLoader = new THREE.TextureLoader();
        textureLoader.setCrossOrigin('anonymous');

        const flareGroup = new THREE.Group();
        flareGroup.scale.setScalar(1.25);
        flareGroup.visible = false;
        flareGroup.renderOrder = 10;
        scene.add(flareGroup);

        const flareScales = [0.5, 1.25, 0.75, 1.5, 2.0];
        let flareInstanced = null;

        const rayGroup = new THREE.Group();
        scene.add(rayGroup);

        const prismGroup = new THREE.Group();
        prismGroup.position.set(0, 0, 0);
        scene.add(prismGroup);

        const rayStart = new THREE.Vector3(-10, -0.05, 0);
        const rayEnd = new THREE.Vector3(0, 0, 0);
        const rayPositions = new Float32Array(33);
        let rayCount = 0;
        let rayIntersecting = false;

        const gltfLoader = new GLTFLoader();
        gltfLoader.setCrossOrigin('anonymous');

        Promise.all([
          textureLoader.loadAsync('https://cf-cdn.obsidianui.dev/effects/v-prism/lensflare2.png'),
          textureLoader.loadAsync('https://cf-cdn.obsidianui.dev/effects/v-prism/lensflare0_bw.jpg'),
          textureLoader.loadAsync('https://cf-cdn.obsidianui.dev/effects/v-prism/lensflare3.png'),
          textureLoader.loadAsync('https://cf-cdn.obsidianui.dev/effects/v-prism/lensflare0_bw.png'),
          gltfLoader.loadAsync('https://cf-cdn.obsidianui.dev/effects/v-prism/prism.glb'),
        ]).then(([streakTex, glowTex, flareDotTex, flareGlowTex, gltf]) => {
          const blendProps = {
            transparent: true,
            opacity: 1,
            blending: THREE.AdditiveBlending,
            depthWrite: false,
            toneMapped: false,
          };

          flareInstanced = new THREE.InstancedMesh(
            planeGeo,
            new THREE.MeshBasicMaterial({ map: flareDotTex, ...blendProps, opacity: 0.12 }),
            flareScales.length
          );
          flareInstanced.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
          flareInstanced.count = flareScales.length;
          flareGroup.add(flareInstanced);

          const flareCore = new THREE.Mesh(
            planeGeo,
            new THREE.MeshBasicMaterial({ map: flareGlowTex, ...blendProps, opacity: 0.75 })
          );
          flareCore.scale.setScalar(0.12);
          flareGroup.add(flareCore);

          const flareHalo = new THREE.Mesh(
            planeGeo,
            new THREE.MeshBasicMaterial({ map: flareGlowTex, ...blendProps, opacity: 0.1 })
          );
          flareGroup.add(flareHalo);

          const flareStreak = new THREE.Mesh(
            planeGeo,
            new THREE.MeshBasicMaterial({ map: streakTex, ...blendProps, opacity: 0.08 })
          );
          flareStreak.rotation.z = Math.PI / 2;
          flareStreak.scale.set(12.5, 20, 1);
          flareGroup.add(flareStreak);

          rayDarkMat = new THREE.MeshBasicMaterial({
            map: streakTex,
            color: '#686868',
            opacity: 1.5,
            transparent: false,
            blending: THREE.AdditiveBlending,
            depthWrite: false,
            toneMapped: false,
          });

          rayLineMesh = new THREE.InstancedMesh(planeGeo, rayDarkMat, 100);
          rayLineMesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);

          rayGlowMesh = new THREE.InstancedMesh(
            planeGeo,
            new THREE.MeshBasicMaterial({
              map: glowTex,
              transparent: true,
              blending: THREE.AdditiveBlending,
              depthWrite: false,
              toneMapped: false,
            }),
            100
          );
          rayGlowMesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
          rayGroup.add(rayLineMesh, rayGlowMesh);

          const coneObj = gltf.scene.getObjectByName('Cone');

          rayHitProxy = new THREE.Mesh(
            new THREE.CylinderGeometry(1, 1, 1, 3, 1),
            new THREE.MeshBasicMaterial()
          );
          rayHitProxy.rotation.set(Math.PI / 2, Math.PI, 0);
          rayHitProxy.scale.setScalar(1.9);
          rayHitProxy.visible = false;
          prismGroup.add(rayHitProxy);

          prismPhysicalMat = new THREE.MeshPhysicalMaterial({
            clearcoat: 1,
            clearcoatRoughness: 0,
            roughness: settings.roughness,
            toneMapped: false,
            transmission: 1,
            ior: settings.ior,
            thickness: settings.thickness,
            color: new THREE.Color(settings.prismTint),
          });

          prismMesh = new THREE.Mesh(coneObj.geometry, prismPhysicalMat);
          prismMesh.position.set(0, 0, 0.6);
          prismMesh.renderOrder = 10;
          prismMesh.scale.setScalar(2);
          prismGroup.add(prismMesh);

          updateRayPhysics();
        });

        const raycaster = new THREE.Raycaster();
        const scratchMat4 = new THREE.Matrix4();
        const scratchPos = new THREE.Vector3();
        const scratchScale = new THREE.Vector3();
        const scratchDir = new THREE.Vector3();
        const scratchExt = new THREE.Vector3();
        const vecA = new THREE.Vector3();
        const vecB = new THREE.Vector3();
        const vecDir = new THREE.Vector3();

        function setRay(start, end) {
          rayStart.set(...start);
          rayEnd.set(...end);
          updateRayPhysics();
        }

        function updateRayPhysics() {
          if (!rayHitProxy) return;

          vecA.copy(rayStart);
          vecB.copy(rayEnd);
          vecDir.subVectors(vecB, vecA).normalize();

          rayCount = 0;
          vecA.toArray(rayPositions, rayCount++ * 3);

          raycaster.set(vecA, vecDir);
          const hits = raycaster.intersectObject(rayHitProxy, false);
          const hit = hits[0];

          if (hit && hit.face) {
            const hitPoint = hit.point;
            const hitNormal = hit.face.normal;

            hitPoint.toArray(rayPositions, rayCount++ * 3);
            rayIntersecting = true;

            flareGroup.visible = true;
            flareGroup.position.set(hitPoint.x, hitPoint.y, -0.5);
            flareGroup.rotation.set(0, 0, -Math.atan2(vecDir.x, vecDir.y));

            let j = Math.atan2(-hitPoint.y, -hitPoint.x);
            const Z = Math.atan2(hitNormal.y, hitNormal.x);
            const re = j - Z;
            const ve = snellDeflection(re, settings.ior) * 6;
            j += ve;

            rainbowMesh.rotation.z = j;
            spotLight.target.position.set(Math.cos(j), Math.sin(j), 0);
            spotLight.target.updateMatrixWorld();
          } else {
            rayIntersecting = false;
            flareGroup.visible = false;
            scratchExt.copy(vecDir).multiplyScalar(20);
            vecB.addVectors(vecA, scratchExt).toArray(rayPositions, rayCount++ * 3);
          }

          if (rayLineMesh && rayGlowMesh) {
            const stride = 4;
            const beamWidth = 8;
            const segs = rayCount - 1;
            for (let i = 0; i < segs; i++) {
              vecA.fromArray(rayPositions, i * 3);
              vecB.fromArray(rayPositions, i * 3 + 3);
              scratchDir.subVectors(vecB, vecA).normalize();
              scratchPos.addVectors(vecA, vecB).multiplyScalar(0.5);
              const rotZ = Math.atan2(scratchDir.y, scratchDir.x);
              const scX = vecB.distanceTo(vecA) * stride;

              scratchMat4.makeRotationZ(rotZ);
              scratchMat4.setPosition(scratchPos);
              scratchScale.set(scX, beamWidth, 1);
              scratchMat4.scale(scratchScale);
              rayLineMesh.setMatrixAt(i, scratchMat4);
            }
            rayLineMesh.count = segs;
            rayLineMesh.instanceMatrix.needsUpdate = true;

            scratchMat4.identity();
            scratchMat4.makeScale(0, 0, 0);
            rayGlowMesh.setMatrixAt(0, scratchMat4);

            scratchScale.set(0.75, 0.75, 1);
            for (let i = 1; i < segs; i++) {
              scratchPos.fromArray(rayPositions, i * 3);
              scratchMat4.identity();
              scratchMat4.setPosition(scratchPos);
              scratchMat4.scale(scratchScale);
              rayGlowMesh.setMatrixAt(i, scratchMat4);
            }
            rayGlowMesh.count = segs;
            rayGlowMesh.instanceMatrix.needsUpdate = true;
          }
        }

        function aimRayAt(clientX, clientY) {
          const rect = container.getBoundingClientRect();
          const Q = getZoomScale(width, height);
          const relX = clientX - rect.left;
          const relY = clientY - rect.top;
          const re = (relX - width / 2) / Q;
          const ve = (height / 2 - relY) / Q;

          let W = -re;
          let Le = -ve;
          const hyp = Math.hypot(W, Le);
          if (hyp < 0.01) return;
          W /= hyp;
          Le /= hyp;

          setRay([-W * 10, -Le * 10, 0], [0, 0, 0]);
        }

        let isPointerDown = false;
        let pendingX = null;
        let pendingY = null;

        container.addEventListener('pointerdown', (e) => {
          if (e.button !== 0 || !e.isPrimary) return;
          isPointerDown = true;
          container.setPointerCapture(e.pointerId);
          aimRayAt(e.clientX, e.clientY);
        });
        container.addEventListener('pointermove', (e) => {
          if (isPointerDown) {
            pendingX = e.clientX;
            pendingY = e.clientY;
          }
        });
        const stopDrag = () => {
          isPointerDown = false;
          pendingX = null;
          pendingY = null;
        };
        container.addEventListener('pointerup', stopDrag);
        container.addEventListener('pointercancel', stopDrag);

        setTimeout(() => setRay([-10, -0.05, 0], [0, 0, 0]), 250);

        const handleResize = () => {
          width = Math.max(1, container.clientWidth || window.innerWidth);
          height = Math.max(1, container.clientHeight || window.innerHeight);
          renderer.setSize(width, height, false);
          composer.setSize(width, height);
          camera.left = width / -2;
          camera.right = width / 2;
          camera.top = height / 2;
          camera.bottom = height / -2;
          camera.zoom = getZoomScale(width, height);
          camera.updateProjectionMatrix();
          updateRainbowScale();
          updateRayPhysics();
        };
        new ResizeObserver(handleResize).observe(container);
        window.addEventListener('resize', handleResize);

        let prevTime = performance.now();
        let elapsedTime = 0;
        const dummyObj = new THREE.Object3D();

        function animate(currentTime) {
          requestAnimationFrame(animate);
          if (pendingX !== null && pendingY !== null) {
            aimRayAt(pendingX, pendingY);
            pendingX = null;
            pendingY = null;
          }
          const delta = Math.min((currentTime - prevTime) / 1000, 0.1);
          prevTime = currentTime;
          elapsedTime += delta;

          const targetEmissive = rayIntersecting ? settings.rainbowGlow : 0;
          rainbowMaterial.uniforms.emissiveIntensity.value = THREE.MathUtils.lerp(
            rainbowMaterial.uniforms.emissiveIntensity.value,
            targetEmissive,
            0.1
          );
          rainbowMaterial.uniforms.time.value += delta * rainbowMaterial.uniforms.speed.value;
          spotLight.intensity = rainbowMaterial.uniforms.emissiveIntensity.value * settings.spotIntensity;
          ambientLight.intensity = THREE.MathUtils.lerp(ambientLight.intensity, settings.ambientLight, 0.05);

          if (flareGroup.visible && flareInstanced) {
            flareScales.forEach((sc, f) => {
              dummyObj.scale.setScalar(sc);
              dummyObj.position.x = (Math[sc > 1 ? 'sin' : 'cos']((elapsedTime * sc) / 2) * sc) / 8;
              dummyObj.position.y = (Math[sc > 1 ? 'cos' : 'atan'](elapsedTime * sc) * sc) / 5;
              dummyObj.position.z = f === flareScales.length - 1 ? -0.7 : 0;
              dummyObj.updateMatrix();
              flareInstanced.setMatrixAt(f, dummyObj.matrix);
            });
            flareInstanced.instanceMatrix.needsUpdate = true;
          }

          composer.render();
        }
        requestAnimationFrame(animate);
      </script>
    </body>
    </html>
    """
}
