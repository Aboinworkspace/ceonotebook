/// IEEE 754 binary16 conversion done by hand, because `Float16` isn't available on Intel Macs
/// (Mac Catalyst still runs there). Rounds to nearest, ties to even.
enum Half {
    static func bits(from value: Float) -> UInt16 {
        let bits = value.bitPattern
        let sign = UInt16((bits >> 16) & 0x8000)
        let exponent = Int((bits >> 23) & 0xFF)
        var mantissa = bits & 0x7F_FFFF

        if exponent == 0xFF {  // Inf or NaN; keep NaN quiet and non-zero
            return sign | 0x7C00 | (mantissa != 0 ? 0x200 : 0)
        }
        let halfExponent = exponent - 127 + 15
        if halfExponent >= 0x1F {  // overflow → infinity
            return sign | 0x7C00
        }
        if halfExponent <= 0 {  // subnormal half or zero
            if halfExponent < -10 { return sign }
            mantissa |= 0x80_0000
            let shift = UInt32(14 - halfExponent)
            return sign | UInt16(roundShift(mantissa, by: shift))
        }
        // Normal: rounding may carry into the exponent, which is still the correct result.
        let combined = UInt32(halfExponent) << 23 | mantissa
        return sign | UInt16(roundShift(combined, by: 13))
    }

    static func value(from bits: UInt16) -> Float {
        let sign = UInt32(bits & 0x8000) << 16
        let exponent = UInt32((bits >> 10) & 0x1F)
        let mantissa = UInt32(bits & 0x3FF)

        switch exponent {
        case 0 where mantissa == 0:
            return Float(bitPattern: sign)
        case 0:  // subnormal
            let magnitude = Float(mantissa) / 1024 / 16384
            return sign != 0 ? -magnitude : magnitude
        case 0x1F:
            return Float(bitPattern: sign | 0x7F80_0000 | mantissa << 13)
        default:
            return Float(bitPattern: sign | (exponent + 112) << 23 | mantissa << 13)
        }
    }

    /// Nearest `Float` that survives a round trip through half precision.
    static func quantize(_ value: Float) -> Float { Half.value(from: Half.bits(from: value)) }

    private static func roundShift(_ value: UInt32, by shift: UInt32) -> UInt32 {
        let truncated = value >> shift
        let remainder = value & ((1 << shift) - 1)
        let halfway = UInt32(1) << (shift - 1)
        if remainder > halfway || (remainder == halfway && truncated & 1 == 1) {
            return truncated + 1
        }
        return truncated
    }
}
