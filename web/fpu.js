/* ============================================================================
 * fpu.js — Bit-for-bit JavaScript model of the 16-bit VHDL Floating-Point Unit
 * Matches src/*.vhd exactly (1 sign, 6 exp excess-31, 9 mantissa).
 * ============================================================================ */

(function (global) {
    'use strict';

    const CANON_NAN = 0x7F00;
    const EXP_BIAS = 31;

    function toSigned8(val) {
        const v = val & 0xFF;
        return (v & 0x80) ? (v - 256) : v;
    }

    function unpackDetect(fpIn) {
        const fp = fpIn & 0xFFFF;
        const sign = (fp >>> 15) & 1;
        const exp = (fp >>> 9) & 0x3F;
        const frac = fp & 0x1FF;

        if (exp === 0) {
            // Zero and subnormal inputs are treated as zero
            return { sign, exp: 0, mant: 0, isZero: 1, isInf: 0, isNan: 0 };
        }
        if (exp === 0x3F) {
            if (frac === 0) {
                return { sign, exp, mant: frac, isZero: 0, isInf: 1, isNan: 0 };
            }
            return { sign, exp, mant: frac, isZero: 0, isInf: 0, isNan: 1 };
        }
        // Normal: prepend implicit leading 1
        return { sign, exp, mant: (1 << 9) | frac, isZero: 0, isInf: 0, isNan: 0 };
    }

    function expCompare(a, b, opSub) {
        const effSignB = b.sign ^ (opSub & 1);
        const effSub = a.sign ^ effSignB;
        const magA = (a.exp << 10) | a.mant;
        const magB = (b.exp << 10) | b.mant;

        if (magA >= magB) {
            return {
                signRes: a.sign,
                effSub,
                expLg: a.exp,
                expDiff: (a.exp - b.exp) & 0x3F,
                mantLg: a.mant,
                mantSm: b.mant
            };
        }
        return {
            signRes: effSignB,
            effSub,
            expLg: b.exp,
            expDiff: (b.exp - a.exp) & 0x3F,
            mantLg: b.mant,
            mantSm: a.mant
        };
    }

    function alignShifter(mantIn, expDiff) {
        const shift = expDiff & 0x3F;
        if (shift === 0) {
            return (mantIn << 3) & 0x1FFF;
        }
        if (shift >= 12) {
            return mantIn !== 0 ? 1 : 0;
        }
        const ext = ((mantIn << 2) & 0xFFF) >>> shift;
        let sticky = 0;
        if (shift >= 3) {
            for (let i = 0; i <= 9; i++) {
                if (i <= shift - 3) {
                    sticky |= (mantIn >>> i) & 1;
                }
            }
        }
        return ((ext << 1) | sticky) & 0x1FFF;
    }

    function mantissaAlu(mantLg, mantSmAligned, effSub) {
        const lg = ((mantLg << 3) & 0x3FFF);
        const sm = mantSmAligned & 0x1FFF;
        const raw = effSub === 0 ? ((lg + sm) & 0x3FFF) : ((lg - sm) & 0x3FFF);
        return { mantRaw: raw, isZeroRes: raw === 0 ? 1 : 0 };
    }

    function normalizer(mantRaw, expIn, isZeroRes) {
        const vExp = toSigned8(expIn & 0x3F);
        if (isZeroRes === 1) {
            return { mantNorm: 0, grs: 0, expNorm: 0 };
        }
        if (((mantRaw >>> 13) & 1) === 1) {
            const mantNorm = (mantRaw >>> 4) & 0x3FF;
            const g = (mantRaw >>> 3) & 1;
            const r = (mantRaw >>> 2) & 1;
            const s = ((mantRaw >>> 1) & 1) | (mantRaw & 1);
            return { mantNorm, grs: (g << 2) | (r << 1) | s, expNorm: toSigned8(vExp + 1) };
        }
        let lzc = 0;
        let found = false;
        for (let i = 12; i >= 0; i--) {
            if (!found && (((mantRaw >>> i) & 1) === 1)) {
                lzc = 12 - i;
                found = true;
            }
        }
        if (!found) {
            return { mantNorm: 0, grs: 0, expNorm: 0 };
        }
        const shifted = ((mantRaw & 0x1FFF) << lzc) & 0x1FFF;
        return {
            mantNorm: (shifted >>> 3) & 0x3FF,
            grs: shifted & 0x7,
            expNorm: toSigned8(vExp - lzc)
        };
    }

    function mantissaMul(mantA, mantB, expA, expB) {
        const prod = mantA * mantB; // max 1023*1023 = 1046529 < 2^20
        const vExp = toSigned8(expA + expB - EXP_BIAS);
        let sticky = 0;

        if (((prod >>> 19) & 1) === 1) {
            const mantNorm = (prod >>> 10) & 0x3FF;
            for (let i = 0; i <= 7; i++) {
                sticky |= (prod >>> i) & 1;
            }
            const g = (prod >>> 9) & 1;
            const r = (prod >>> 8) & 1;
            return { mantNorm, grs: (g << 2) | (r << 1) | sticky, expNorm: toSigned8(vExp + 1) };
        }
        const mantNorm = (prod >>> 9) & 0x3FF;
        for (let i = 0; i <= 6; i++) {
            sticky |= (prod >>> i) & 1;
        }
        const g = (prod >>> 8) & 1;
        const r = (prod >>> 7) & 1;
        return { mantNorm, grs: (g << 2) | (r << 1) | sticky, expNorm: vExp };
    }

    function mantissaDiv(mantA, mantB, expA, expB) {
        let rem = mantA & 0x7FF;
        const div = mantB & 0x7FF;
        let q = 0;
        const expDiff = toSigned8(expA - expB + EXP_BIAS);

        for (let iter = 12; iter >= 0; iter--) {
            let qBit = 0;
            let remNext = 0;
            if (rem >= div) {
                qBit = 1;
                remNext = ((rem - div) << 1) & 0x7FF;
            } else {
                qBit = 0;
                remNext = (rem << 1) & 0x7FF;
            }
            q = ((q << 1) | qBit) & 0x1FFF;
            rem = remNext;
        }

        const sticky = rem !== 0 ? 1 : 0;
        if (((q >>> 12) & 1) === 1) {
            const mantNorm = (q >>> 3) & 0x3FF;
            const g = (q >>> 2) & 1;
            const r = (q >>> 1) & 1;
            const s = (q & 1) | sticky;
            return { mantNorm, grs: (g << 2) | (r << 1) | s, expNorm: expDiff };
        }
        const mantNorm = (q >>> 2) & 0x3FF;
        const g = (q >>> 1) & 1;
        const r = q & 1;
        return { mantNorm, grs: (g << 2) | (r << 1) | sticky, expNorm: toSigned8(expDiff - 1) };
    }

    function rounder(mantIn, grsIn, expIn) {
        const g = (grsIn >>> 2) & 1;
        const r = (grsIn >>> 1) & 1;
        const s = grsIn & 1;
        const lsb = mantIn & 1;
        const roundUp = g & (r | s | lsb);

        if (roundUp === 1) {
            const sum = (mantIn & 0x3FF) + 1;
            if (((sum >>> 10) & 1) === 1) {
                return { mantOut: (sum >>> 1) & 0x3FF, expOut: toSigned8(expIn + 1) };
            }
            return { mantOut: sum & 0x3FF, expOut: toSigned8(expIn) };
        }
        return { mantOut: mantIn & 0x3FF, expOut: toSigned8(expIn) };
    }

    function packer(signIn, expIn, mantIn, isZeroRes, forceNan, forceInf, forceZero, forceSign, useForceSign) {
        const vSign = useForceSign ? (forceSign & 1) : (signIn & 1);
        const vExp = toSigned8(expIn);

        if (forceNan) {
            return { fpOut: CANON_NAN, flagZero: 0, flagInf: 0, flagNan: 1 };
        }
        if (forceInf) {
            return { fpOut: (vSign << 15) | (0x3F << 9), flagZero: 0, flagInf: 1, flagNan: 0 };
        }
        if (forceZero || isZeroRes) {
            return { fpOut: (vSign << 15), flagZero: 1, flagInf: 0, flagNan: 0 };
        }
        if (vExp >= 63) {
            return { fpOut: (vSign << 15) | (0x3F << 9), flagZero: 0, flagInf: 1, flagNan: 0 };
        }
        if (vExp <= 0) {
            return { fpOut: (vSign << 15), flagZero: 1, flagInf: 0, flagNan: 0 };
        }
        return {
            fpOut: ((vSign << 15) | ((vExp & 0x3F) << 9) | (mantIn & 0x1FF)) & 0xFFFF,
            flagZero: 0,
            flagInf: 0,
            flagNan: 0
        };
    }

    function fpuCompute(opA, opB, opSel) {
        const op = opSel & 0x3;
        const a = unpackDetect(opA);
        const b = unpackDetect(opB);
        const isSpecial = (a.isNan | b.isNan | a.isInf | b.isInf | a.isZero | b.isZero) === 1;

        let signRes = 0;
        let isZeroRes = 0;
        let forceNan = 0;
        let forceInf = 0;
        let forceZero = 0;
        let forceSign = 0;
        let useForceSign = 0;
        let mantRnd = 0;
        let expRnd = 0;

        if (isSpecial) {
            const effSignB = b.sign ^ (op & 1);
            const xorSign = a.sign ^ b.sign;

            if (a.isNan || b.isNan) {
                forceNan = 1;
            } else if (op === 0 || op === 1) {
                if (a.isInf && b.isInf) {
                    if (a.sign !== effSignB) {
                        forceNan = 1;
                    } else {
                        forceInf = 1;
                        forceSign = a.sign;
                        useForceSign = 1;
                    }
                } else if (a.isInf) {
                    forceInf = 1;
                    forceSign = a.sign;
                    useForceSign = 1;
                } else if (b.isInf) {
                    forceInf = 1;
                    forceSign = effSignB;
                    useForceSign = 1;
                } else if (a.isZero && b.isZero) {
                    forceZero = 1;
                    forceSign = a.sign & effSignB;
                    useForceSign = 1;
                } else if (a.isZero) {
                    signRes = effSignB;
                    expRnd = toSigned8(b.exp);
                    mantRnd = b.mant;
                } else {
                    signRes = a.sign;
                    expRnd = toSigned8(a.exp);
                    mantRnd = a.mant;
                }
            } else if (op === 2) {
                if ((a.isInf && b.isZero) || (a.isZero && b.isInf)) {
                    forceNan = 1;
                } else if (a.isInf || b.isInf) {
                    forceInf = 1;
                    forceSign = xorSign;
                    useForceSign = 1;
                } else {
                    forceZero = 1;
                    forceSign = xorSign;
                    useForceSign = 1;
                }
            } else {
                // op === 3 (DIV)
                if ((a.isInf && b.isInf) || (a.isZero && b.isZero)) {
                    forceNan = 1;
                } else if (a.isInf || b.isZero) {
                    forceInf = 1;
                    forceSign = xorSign;
                    useForceSign = 1;
                } else {
                    forceZero = 1;
                    forceSign = xorSign;
                    useForceSign = 1;
                }
            }
        } else {
            // Normal operands
            if (op === 0 || op === 1) {
                const cmp = expCompare(a, b, op & 1);
                signRes = cmp.signRes;
                const aligned = alignShifter(cmp.mantSm, cmp.expDiff);
                const alu = mantissaAlu(cmp.mantLg, aligned, cmp.effSub);
                isZeroRes = alu.isZeroRes;
                if (isZeroRes === 1) {
                    signRes = 0; // exact cancellation yields +0
                }
                const norm = normalizer(alu.mantRaw, cmp.expLg, isZeroRes);
                const rnd = rounder(norm.mantNorm, norm.grs, norm.expNorm);
                mantRnd = rnd.mantOut;
                expRnd = rnd.expOut;
            } else if (op === 2) {
                signRes = a.sign ^ b.sign;
                const mul = mantissaMul(a.mant, b.mant, a.exp, b.exp);
                const rnd = rounder(mul.mantNorm, mul.grs, mul.expNorm);
                mantRnd = rnd.mantOut;
                expRnd = rnd.expOut;
            } else {
                signRes = a.sign ^ b.sign;
                const div = mantissaDiv(a.mant, b.mant, a.exp, b.exp);
                const rnd = rounder(div.mantNorm, div.grs, div.expNorm);
                mantRnd = rnd.mantOut;
                expRnd = rnd.expOut;
            }
        }

        const packed = packer(signRes, expRnd, mantRnd, isZeroRes, forceNan, forceInf, forceZero, forceSign, useForceSign);
        return {
            result: packed.fpOut,
            flagZero: packed.flagZero,
            flagInf: packed.flagInf,
            flagNan: packed.flagNan
        };
    }

    function fp16Breakdown(fpIn) {
        const fp = fpIn & 0xFFFF;
        const sign = (fp >>> 15) & 1;
        const exp = (fp >>> 9) & 0x3F;
        const frac = fp & 0x1FF;

        let kind = 'normal';
        let value = 0;
        let unbiasedExp = exp - EXP_BIAS;

        if (exp === 0) {
            kind = frac === 0 ? 'zero' : 'subnormal (→ 0)';
            value = sign ? -0 : 0;
            unbiasedExp = null;
        } else if (exp === 0x3F) {
            if (frac === 0) {
                kind = sign ? '-Infinity' : '+Infinity';
                value = sign ? -Infinity : Infinity;
            } else {
                kind = 'NaN';
                value = NaN;
            }
            unbiasedExp = null;
        } else {
            const sig = 1 + frac / 512;
            value = (sign ? -1 : 1) * sig * Math.pow(2, unbiasedExp);
        }

        return {
            hex: '0x' + fp.toString(16).toUpperCase().padStart(4, '0'),
            sign,
            signStr: sign.toString(2),
            exp,
            expBin: exp.toString(2).padStart(6, '0'),
            unbiasedExp,
            frac,
            fracBin: frac.toString(2).padStart(9, '0'),
            kind,
            value
        };
    }

    function fp16ToDecimalString(fpIn) {
        const b = fp16Breakdown(fpIn);
        if (b.kind === 'NaN') return 'NaN';
        if (b.kind === '+Infinity') return '+Inf';
        if (b.kind === '-Infinity') return '-Inf';
        if (b.kind === 'zero' || b.kind.startsWith('subnormal')) {
            return b.sign ? '-0' : '0';
        }
        const abs = Math.abs(b.value);
        if (abs >= 1e-4 && abs < 1e6) {
            return Number(b.value.toPrecision(6)).toString();
        }
        return b.value.toExponential(4);
    }

    function decimalToFp16(input) {
        const raw = String(input).trim().toLowerCase();
        if (raw === '' || raw === 'nan') return CANON_NAN;
        if (raw === 'inf' || raw === '+inf' || raw === 'infinity' || raw === '+infinity') return 0x7E00;
        if (raw === '-inf' || raw === '-infinity') return 0xFE00;

        const num = Number(raw);
        if (Number.isNaN(num)) return CANON_NAN;
        if (!Number.isFinite(num)) return num < 0 ? 0xFE00 : 0x7E00;
        if (num === 0) return Object.is(num, -0) ? 0x8000 : 0x0000;

        const sign = num < 0 ? 1 : 0;
        let abs = Math.abs(num);

        // Compute unbiased exponent via floor(log2(abs)) with correction
        let e = Math.floor(Math.log2(abs));
        while (abs / Math.pow(2, e) >= 2) e++;
        while (abs / Math.pow(2, e) < 1) e--;

        const biased = e + EXP_BIAS;
        if (biased <= 0) {
            return sign << 15; // underflow -> signed zero
        }
        if (biased >= 63) {
            return (sign << 15) | (0x3F << 9); // overflow -> signed inf
        }

        const scaled = (abs / Math.pow(2, e)) * 512; // 1.M * 2^9 in [512, 1024)
        const floorVal = Math.floor(scaled);
        const rem = scaled - floorVal;

        // Round to nearest even
        let rounded = floorVal;
        if (rem > 0.5 || (rem === 0.5 && (floorVal & 1) === 1)) {
            rounded = floorVal + 1;
        }

        let finalExp = biased;
        let finalMant = rounded;
        if (rounded >= 1024) {
            finalMant = 512;
            finalExp += 1;
        }
        if (finalExp >= 63) {
            return (sign << 15) | (0x3F << 9);
        }
        return ((sign << 15) | (finalExp << 9) | (finalMant & 0x1FF)) & 0xFFFF;
    }

    const TB_VECTORS = [
        { a: 0x3F00, b: 0x3F00, op: 0, exp: 0x4100, z: 0, i: 0, n: 0, label: '1.5 + 1.5 = 3.0' },
        { a: 0x4100, b: 0x3E00, op: 1, exp: 0x4000, z: 0, i: 0, n: 0, label: '3.0 - 1.0 = 2.0' },
        { a: 0x3E00, b: 0x3E00, op: 1, exp: 0x0000, z: 1, i: 0, n: 0, label: '1.0 - 1.0 = +0' },
        { a: 0x7E00, b: 0x7E00, op: 1, exp: 0x7F00, z: 0, i: 0, n: 1, label: '+inf - +inf = NaN' },
        { a: 0x7F01, b: 0x3E00, op: 0, exp: 0x7F00, z: 0, i: 0, n: 1, label: 'NaN + 1.0 = NaN' },
        { a: 0x8000, b: 0x8000, op: 0, exp: 0x8000, z: 1, i: 0, n: 0, label: '-0 + -0 = -0' },
        { a: 0x8000, b: 0x0000, op: 0, exp: 0x0000, z: 1, i: 0, n: 0, label: '-0 + +0 = +0' },
        { a: 0x3E00, b: 0x2A00, op: 0, exp: 0x3E00, z: 0, i: 0, n: 0, label: 'RNE tie even -> 1.0' },
        { a: 0x3E01, b: 0x2A00, op: 0, exp: 0x3E02, z: 0, i: 0, n: 0, label: 'RNE tie odd -> +1 ulp' },
        { a: 0x7DFF, b: 0x7DFF, op: 0, exp: 0x7E00, z: 0, i: 1, n: 0, label: 'Overflow -> +inf' },
        { a: 0x0200, b: 0x0201, op: 1, exp: 0x8000, z: 1, i: 0, n: 0, label: 'Underflow -> -0' },
        { a: 0x4000, b: 0x4100, op: 2, exp: 0x4300, z: 0, i: 0, n: 0, label: '2.0 * 3.0 = 6.0' },
        { a: 0xC000, b: 0x4100, op: 2, exp: 0xC300, z: 0, i: 0, n: 0, label: '-2.0 * 3.0 = -6.0' },
        { a: 0x0000, b: 0x7E00, op: 2, exp: 0x7F00, z: 0, i: 0, n: 1, label: '0 * inf = NaN' },
        { a: 0x7C00, b: 0x7C00, op: 2, exp: 0x7E00, z: 0, i: 1, n: 0, label: 'Mul overflow -> +inf' },
        { a: 0x0400, b: 0x0400, op: 2, exp: 0x0000, z: 1, i: 0, n: 0, label: 'Mul underflow -> +0' },
        { a: 0x4300, b: 0x4100, op: 3, exp: 0x4000, z: 0, i: 0, n: 0, label: '6.0 / 3.0 = 2.0' },
        { a: 0x4000, b: 0x0000, op: 3, exp: 0x7E00, z: 0, i: 1, n: 0, label: '2.0 / 0.0 = +inf' },
        { a: 0x0000, b: 0x0000, op: 3, exp: 0x7F00, z: 0, i: 0, n: 1, label: '0 / 0 = NaN' }
    ];

    const api = {
        CANON_NAN,
        EXP_BIAS,
        unpackDetect,
        fpuCompute,
        fp16Breakdown,
        fp16ToDecimalString,
        decimalToFp16,
        TB_VECTORS
    };

    if (typeof module !== 'undefined' && module.exports) {
        module.exports = api;
    } else {
        global.FPU16 = api;
    }
})(typeof window !== 'undefined' ? window : globalThis);
