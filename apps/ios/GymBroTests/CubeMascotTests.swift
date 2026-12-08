import Testing
@testable import GymBro

struct CubeMascotTests {
    @Test func restOutlineIsAClosedSoftSquare() {
        #expect(CubeRest.built.x.count == 20)
        #expect(CubeRest.built.area > 1000)
        for length in CubeRest.built.lengths {
            #expect(length > 1)
            #expect(length < 40)
        }
    }

    @Test func idleBreathingStaysNearTheRestShape() {
        let cube = CubeSoftBody()
        for _ in 0 ..< 90 {
            cube.step(dt: 0.016)
        }
        for index in 0 ..< CubeRest.count {
            let dx = cube.x[index] - CubeRest.built.x[index]
            let dy = cube.y[index] - CubeRest.built.y[index]
            #expect(dx.isFinite)
            #expect(dy.isFinite)
            #expect((dx * dx + dy * dy).squareRoot() <= CubeRest.maxStretch + 0.01)
        }
    }

    @Test func hopLiftsTheCube() {
        let cube = CubeSoftBody()
        cube.play(.hop)
        for _ in 0 ..< 8 {
            cube.step(dt: 0.016)
        }
        #expect(cube.oy < -1)
    }

    @Test func dragThenReleaseStaysFinite() {
        let cube = CubeSoftBody()
        cube.pointerDown(x: CubeRest.cx, y: CubeRest.cy)
        cube.pointerMove(x: CubeRest.cx + 40, y: CubeRest.cy - 20)
        for _ in 0 ..< 12 {
            cube.step(dt: 0.016)
        }
        cube.pointerUp(vx: 800, vy: -400)
        for _ in 0 ..< 40 {
            cube.step(dt: 0.016)
        }
        #expect(cube.ox.isFinite)
        #expect(cube.oy.isFinite)
        #expect(abs(cube.ox) <= CubeRest.reach + 0.01)
        #expect(abs(cube.oy) <= CubeRest.reach + 0.01)
    }
}
