import CoreGraphics
import Metal
import Testing
@testable import PersonalHealthLab

/// Rendering and layout choices for 1x 21:9 displays at 100 Hz. Synthetic values only.
@MainActor struct DisplayTuningTests {
    @Test func metalPipelineUsesSupportedMultisampling() throws {
        let gpu = try #require(SurfaceGPU.shared)
        #expect(SurfaceGPU.sampleCount == 4)
        #expect(gpu.device.supportsTextureSampleCount(SurfaceGPU.sampleCount))
    }

    /// Draws a synthetic surface into the same attachments MTKView builds: 4× MSAA color and
    /// depth in memoryless storage, resolved to a 1x texture. A mismatch fails here, not in the app.
    @Test func multisampledSurfaceRendersIntoMemorylessAttachments() throws {
        let gpu = try #require(SurfaceGPU.shared)
        func texture(_ format: MTLPixelFormat, samples: Int, storage: MTLStorageMode, usage: MTLTextureUsage) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: 320, height: 180, mipmapped: false)
            d.textureType = samples > 1 ? .type2DMultisample : .type2D
            d.sampleCount = samples
            d.storageMode = storage
            d.usage = usage
            return try #require(gpu.device.makeTexture(descriptor: d))
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = try texture(.bgra8Unorm, samples: SurfaceGPU.sampleCount, storage: .memoryless, usage: .renderTarget)
        pass.colorAttachments[0].resolveTexture = try texture(.bgra8Unorm, samples: 1, storage: .private, usage: [.renderTarget, .shaderRead])
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = try texture(.depth32Float, samples: SurfaceGPU.sampleCount, storage: .memoryless, usage: .renderTarget)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare

        let samples: [SIMD3<Float>] = (0..<12).map { i in
            let t = Float(i) / 11
            return [t, Float((i * 7) % 12) / 11, 0.5 + 0.4 * sin(6 * t)]
        }
        let mesh = SurfaceFit.mesh(samples, resolution: 8)
        let command = try #require(gpu.queue.makeCommandBuffer())
        let encoder = try #require(command.makeRenderCommandEncoder(descriptor: pass))
        encoder.setRenderPipelineState(gpu.pipeline)
        encoder.setDepthStencilState(gpu.depth)
        var accent = SIMD4<Float>.zero
        var camera = SIMD4<Float>(0.7, 0.54, 1.4, 180.0 / 320.0)
        encoder.setFragmentBytes(&accent, length: 16, index: 0)
        encoder.setVertexBytes(&camera, length: 16, index: 1)
        encoder.setVertexBytes(mesh, length: mesh.count * 16, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: mesh.count)
        let markers = samples.map { SIMD4($0, -2) }
        encoder.setDepthStencilState(gpu.markerDepth)
        encoder.setVertexBytes(markers, length: markers.count * 16, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: markers.count)
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        #expect(command.status == .completed)
        #expect(command.error == nil)
    }

    @Test func markerBufferIsReusedWhenMarkersAreUnchanged() throws {
        let gpu = try #require(SurfaceGPU.shared)
        let view = SurfaceCanvas(frame: .zero, device: gpu.device)
        let markers: [SIMD4<Float>] = [[0, 0, 0, -2], [1, 1, 1, -3]]
        view.points = markers
        let first = try #require(view.pointBuffer)
        view.points = markers
        #expect(view.pointBuffer === first)
        view.points = [[0.5, 0.5, 0.5, -2]]
        #expect(view.pointBuffer !== first)
        view.points = []
        #expect(view.pointBuffer == nil)
    }

    @Test func overviewCardsShareUltrawideWidth() {
        // Detail pane beside the sidebar on a 2560 pt-wide window: both cards side by side.
        #expect(OverviewWorkspace.columnCount(width: 2_200, cards: 2) == 2)
        // Never more columns than cards.
        #expect(OverviewWorkspace.columnCount(width: 4_000, cards: 2) == 2)
        // Narrow pane (inspector open on a half-width window): stack them.
        #expect(OverviewWorkspace.columnCount(width: 600, cards: 2) == 1)
        #expect(OverviewWorkspace.columnCount(width: 0, cards: 2) == 1)
    }
}
