//
//  GingerFloatTests.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

import Testing
@testable import ginger_compiler

struct GingerFloatTests {

    // MARK: - 正常系

    @Test(arguments: [
        0.0,
        1.0,
        -1.0,
        1.5,
        -1.5,
        0.1,
        -0.1,
        3.141592653589793,
        1.0e100,
        -1.0e100,
        1.0e-100,
        -1.0e-100,
    ])
    func acceptsFiniteValues(_ value: Swift.Double) throws {
        let result = try #require(Ginger.Float(value))

        #expect(result.rawValue == value)
        #expect(result.rawValue.bitPattern == value.bitPattern)
    }

    // MARK: - 上限・下限の定義

    @Test
    func definesCorrectBounds() {
        #expect(Ginger.Float.minValue == -Swift.Double.greatestFiniteMagnitude)
        #expect(Ginger.Float.maxValue == Swift.Double.greatestFiniteMagnitude)
        #expect(Ginger.Float.minValue == -Ginger.Float.maxValue)
    }

    // MARK: - 正規化数の境界値

    @Test(arguments: [
        Swift.Double.greatestFiniteMagnitude,
        -Swift.Double.greatestFiniteMagnitude,
        Swift.Double.leastNormalMagnitude,
        -Swift.Double.leastNormalMagnitude,
    ])
    func acceptsNormalBoundaryValues(_ value: Swift.Double) throws {
        let result = try #require(Ginger.Float(value))

        #expect(result.rawValue == value)
        #expect(result.rawValue.isFinite)
        #expect(result.rawValue.isNormal)
    }

    // MARK: - 非正規化数

    @Test(arguments: [
        Swift.Double.leastNonzeroMagnitude,
        -Swift.Double.leastNonzeroMagnitude,
        Swift.Double.leastNormalMagnitude.nextDown,
        -Swift.Double.leastNormalMagnitude.nextDown,
    ])
    func acceptsSubnormalValues(_ value: Swift.Double) throws {
        let result = try #require(Ginger.Float(value))

        #expect(result.rawValue.isSubnormal)
        #expect(result.rawValue.isFinite)
        #expect(result.rawValue != 0.0)
        #expect(result.rawValue.bitPattern == value.bitPattern)
    }

    // MARK: - 正のゼロ

    @Test
    func preservesPositiveZero() throws {
        let result = try #require(Ginger.Float(0.0))

        #expect(result.rawValue.isZero)
        #expect(result.rawValue.sign == .plus)
        #expect(result.rawValue.bitPattern == Swift.Double(0.0).bitPattern)
    }

    // MARK: - 負のゼロ

    @Test
    func preservesNegativeZero() throws {
        let result = try #require(Ginger.Float(-0.0))

        #expect(result.rawValue.isZero)
        #expect(result.rawValue.sign == .minus)
        #expect(result.rawValue.bitPattern == Swift.Double(-0.0).bitPattern)
    }

    // MARK: - NaNの拒否

    @Test
    func rejectsNaN() {
        #expect(Ginger.Float(Swift.Double.nan) == nil)
        #expect(Ginger.Float(-Swift.Double.nan) == nil)
        #expect(Ginger.Float(Swift.Double.signalingNaN) == nil)
    }

    // MARK: - 無限大の拒否

    @Test(arguments: [
        Swift.Double.infinity,
        -Swift.Double.infinity,
    ])
    func rejectsInfinity(_ value: Swift.Double) {
        #expect(Ginger.Float(value) == nil)
    }

    // MARK: - 有限値の範囲外

    @Test
    func rejectsValuesBeyondFiniteBounds() {
        let aboveMax = Ginger.Float.maxValue.nextUp
        let belowMin = Ginger.Float.minValue.nextDown

        #expect(aboveMax.isInfinite)
        #expect(belowMin.isInfinite)
        #expect(Ginger.Float(aboveMax) == nil)
        #expect(Ginger.Float(belowMin) == nil)
    }

    // MARK: - 符号反転

    @Test(arguments: [
        1.0,
        -1.0,
        1.5,
        -1.5,
        Swift.Double.greatestFiniteMagnitude,
        -Swift.Double.greatestFiniteMagnitude,
        Swift.Double.leastNormalMagnitude,
        -Swift.Double.leastNormalMagnitude,
        Swift.Double.leastNonzeroMagnitude,
        -Swift.Double.leastNonzeroMagnitude,
    ])
    func negatesFiniteValues(_ value: Swift.Double) throws {
        let original = try #require(Ginger.Float(value))
        let negated = Ginger.Float(negating: original)

        #expect(negated.rawValue == -value)
        #expect(negated.rawValue.isFinite)
        #expect(negated.rawValue.bitPattern == (-value).bitPattern)
    }

    // MARK: - ゼロの符号反転

    @Test
    func negatesPositiveZero() throws {
        let original = try #require(Ginger.Float(0.0))
        let negated = Ginger.Float(negating: original)

        #expect(negated.rawValue.isZero)
        #expect(negated.rawValue.sign == .minus)
    }

    @Test
    func negatesNegativeZero() throws {
        let original = try #require(Ginger.Float(-0.0))
        let negated = Ginger.Float(negating: original)

        #expect(negated.rawValue.isZero)
        #expect(negated.rawValue.sign == .plus)
    }

    // MARK: - 二重符号反転

    @Test(arguments: [
        0.0,
        -0.0,
        1.5,
        -1.5,
        Swift.Double.greatestFiniteMagnitude,
        -Swift.Double.greatestFiniteMagnitude,
        Swift.Double.leastNonzeroMagnitude,
        -Swift.Double.leastNonzeroMagnitude,
    ])
    func doubleNegationPreservesBitPattern(
        _ value: Swift.Double
    ) throws {
        let original = try #require(Ginger.Float(value))
        let negated = Ginger.Float(negating: original)
        let restored = Ginger.Float(negating: negated)

        #expect(restored == original)
        #expect(restored.rawValue.bitPattern == original.rawValue.bitPattern)
    }

    // MARK: - Equatable

    @Test
    func comparesEqualValues() throws {
        let lhs = try #require(Ginger.Float(1.5))
        let rhs = try #require(Ginger.Float(1.5))

        #expect(lhs == rhs)
    }

    @Test
    func comparesDifferentValues() throws {
        let lhs = try #require(Ginger.Float(1.5))
        let rhs = try #require(Ginger.Float(2.5))

        #expect(lhs != rhs)
    }

    @Test
    func signedZerosAreEqualButHaveDifferentBitPatterns() throws {
        let positive = try #require(Ginger.Float(0.0))
        let negative = try #require(Ginger.Float(-0.0))

        #expect(positive == negative)
        #expect(positive.rawValue.bitPattern != negative.rawValue.bitPattern)
    }

    // MARK: - 隣接する浮動小数点数

    @Test
    func distinguishesAdjacentValues() throws {
        let value = Swift.Double(1.0)

        let lower = try #require(Ginger.Float(value.nextDown))
        let current = try #require(Ginger.Float(value))
        let upper = try #require(Ginger.Float(value.nextUp))

        #expect(lower != current)
        #expect(current != upper)
        #expect(lower != upper)
    }
}
