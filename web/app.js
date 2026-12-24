/* ============================================================================
 * app.js — Interactive Nexys A7-100T UI Controller
 * Uses window.FPU16 from fpu.js (no ES module imports, works over file://).
 * ============================================================================ */

(function () {
    'use strict';

    const FPU = window.FPU16;

    // 7-segment bit order matches seven_seg_driver.vhd: [g, f, e, d, c, b, a] active-low
    const HEX_SEGS = {
        0: '1000000', 1: '1111001', 2: '0100100', 3: '0110000',
        4: '0011001', 5: '0010010', 6: '0000010', 7: '1111000',
        8: '0000000', 9: '0010000', A: '0001000', B: '0000011',
        C: '1000110', D: '0100001', E: '0000110', F: '0001110'
    };

    const OP_META = [
        { char: 'A', label: 'ADD (+)', seg: '0001000' },
        { char: 'S', label: 'SUB (−)', seg: '0010010' },
        { char: 'P', label: 'MUL (×)', seg: '0001100' },
        { char: 'd', label: 'DIV (÷)', seg: '0100001' }
    ];

    // Hardware state mirroring operand_regs.vhd + fpu_core.vhd
    const state = {
        sw: 0x0000,
        regA: 0x0000,
        regB: 0x0000,
        opSel: 0,
        regRes: 0x0000,
        dispSrc: 'A', // 'A' | 'B' | 'RES'
        flagDone: 0,
        flagZero: 0,
        flagInf: 0,
        flagNan: 0
    };

    function createSevenSegSVG(digitIndex) {
        const ns = 'http://www.w3.org/2000/svg';
        const svg = document.createElementNS(ns, 'svg');
        svg.setAttribute('viewBox', '0 0 44 72');
        svg.setAttribute('class', 'seg-digit');
        svg.setAttribute('data-digit', String(digitIndex));

        const polygons = {
            a: '8,4 36,4 32,9 12,9',
            b: '37,6 40,10 40,32 35,35 32,31 32,11',
            c: '35,37 40,40 40,62 37,66 32,61 32,41',
            d: '12,63 32,63 36,68 8,68',
            e: '4,40 9,37 12,41 12,61 7,66 4,62',
            f: '4,10 7,6 12,11 12,31 9,35 4,32',
            g: '10,36 13,32 31,32 34,36 31,40 13,40'
        };

        Object.entries(polygons).forEach(([name, pts]) => {
            const p = document.createElementNS(ns, 'polygon');
            p.setAttribute('points', pts);
            p.setAttribute('class', `seg seg-${name}`);
            svg.appendChild(p);
        });
        return svg;
    }

    function applySegPattern(digitIndex, activeLowBits) {
        const svg = document.querySelector(`.seg-digit[data-digit="${digitIndex}"]`);
        if (!svg) return;
        // activeLowBits order: g f e d c b a (0 = ON, 1 = OFF)
        const names = ['g', 'f', 'e', 'd', 'c', 'b', 'a'];
        names.forEach((name, idx) => {
            const el = svg.querySelector(`.seg-${name}`);
            const isOn = activeLowBits[idx] === '0';
            el.classList.toggle('on', isOn);
        });
    }

    function buildUI() {
        const segBank = document.getElementById('seven-seg-bank');
        for (let d = 7; d >= 0; d--) {
            segBank.appendChild(createSevenSegSVG(d));
        }

        const swBank = document.getElementById('switch-bank');
        for (let bit = 15; bit >= 0; bit--) {
            const item = document.createElement('div');
            const group = bit === 15 ? 'group-sign' : (bit >= 9 ? 'group-exp' : 'group-mant');
            item.className = `sw-item ${group}`;
            item.dataset.bit = String(bit);

            const track = document.createElement('button');
            track.type = 'button';
            track.className = 'sw-track';
            track.setAttribute('aria-label', `Switch SW${bit}`);
            const knob = document.createElement('span');
            knob.className = 'sw-knob';
            track.appendChild(knob);

            const valLabel = document.createElement('span');
            valLabel.className = 'sw-bit';
            valLabel.textContent = '0';

            const idxLabel = document.createElement('span');
            idxLabel.className = 'sw-idx';
            idxLabel.textContent = bit;

            track.addEventListener('click', () => {
                state.sw ^= (1 << bit);
                render();
            });

            item.appendChild(valLabel);
            item.appendChild(track);
            item.appendChild(idxLabel);
            swBank.appendChild(item);
        }
    }

    function getDispVal() {
        if (state.dispSrc === 'A') return state.regA;
        if (state.dispSrc === 'B') return state.regB;
        return state.regRes;
    }

    function renderBreakdownCard(title, fpVal) {
        const b = FPU.fp16Breakdown(fpVal);
        const dec = FPU.fp16ToDecimalString(fpVal);
        const expText = b.unbiasedExp === null
            ? `E=${b.expBin} (${b.exp})`
            : `E=${b.expBin} (${b.exp} → 2^${b.unbiasedExp})`;
        const mantText = b.kind === 'normal' ? `1.${b.fracBin}` : `0.${b.fracBin}`;
        return `
            <div class="bd-row">
                <div class="bd-head">
                    <span class="bd-name">${title}</span>
                    <span class="bd-hex">${b.hex}</span>
                    <span class="bd-dec">= ${dec}</span>
                </div>
                <div class="bd-bits">
                    <span class="pill pill-sign">S=${b.signStr}</span>
                    <span class="pill pill-exp">${expText}</span>
                    <span class="pill pill-mant">M=${mantText}</span>
                    <span class="pill pill-kind">${b.kind}</span>
                </div>
            </div>
        `;
    }

    function render() {
        // Switches
        for (let bit = 0; bit < 16; bit++) {
            const isOn = ((state.sw >>> bit) & 1) === 1;
            const item = document.querySelector(`.sw-item[data-bit="${bit}"]`);
            if (item) {
                item.classList.toggle('on', isOn);
                item.querySelector('.sw-bit').textContent = isOn ? '1' : '0';
            }
        }
        document.getElementById('sw-hex').textContent = '0x' + state.sw.toString(16).toUpperCase().padStart(4, '0');
        document.getElementById('sw-dec').textContent = FPU.fp16ToDecimalString(state.sw);

        // 7-segment display: AN7 = op, AN6..AN4 = blank, AN3..AN0 = dispVal hex
        applySegPattern(7, OP_META[state.opSel].seg);
        applySegPattern(6, '1111111');
        applySegPattern(5, '1111111');
        applySegPattern(4, '1111111');

        const dispVal = getDispVal();
        const hex = dispVal.toString(16).toUpperCase().padStart(4, '0');
        applySegPattern(3, HEX_SEGS[hex[0]]);
        applySegPattern(2, HEX_SEGS[hex[1]]);
        applySegPattern(1, HEX_SEGS[hex[2]]);
        applySegPattern(0, HEX_SEGS[hex[3]]);

        // LEDs
        document.getElementById('led-done').className = 'led' + (state.flagDone ? ' on-green' : '');
        document.getElementById('led-zero').className = 'led' + (state.flagZero ? ' on-blue' : '');
        document.getElementById('led-inf').className = 'led' + (state.flagInf ? ' on-amber' : '');
        document.getElementById('led-nan').className = 'led' + (state.flagNan ? ' on-red' : '');

        const srcName = state.dispSrc === 'A' ? 'Operand A' : (state.dispSrc === 'B' ? 'Operand B' : 'Result');
        document.getElementById('disp-source-label').textContent = srcName;
        document.getElementById('disp-dec-preview').textContent = FPU.fp16ToDecimalString(dispVal);

        // Breakdown panel
        document.getElementById('breakdown-list').innerHTML =
            renderBreakdownCard('Switches (SW15..SW0)', state.sw) +
            renderBreakdownCard('Operand A', state.regA) +
            renderBreakdownCard('Operand B', state.regB) +
            renderBreakdownCard(`Result — ${OP_META[state.opSel].label}`, state.regRes);
    }

    function computeNow() {
        const res = FPU.fpuCompute(state.regA, state.regB, state.opSel);
        state.regRes = res.result;
        state.flagZero = res.flagZero;
        state.flagInf = res.flagInf;
        state.flagNan = res.flagNan;
        state.flagDone = 1;
        state.dispSrc = 'RES';
        render();
    }

    function runReset() {
        state.regA = 0x0000;
        state.regB = 0x0000;
        state.opSel = 0;
        state.regRes = 0x0000;
        state.dispSrc = 'A';
        state.flagDone = 0;
        state.flagZero = 0;
        state.flagInf = 0;
        state.flagNan = 0;
        render();
    }

    function runSelfCheck() {
        let passed = 0;
        const container = document.getElementById('test-results');
        container.innerHTML = '';

        FPU.TB_VECTORS.forEach((v) => {
            const out = FPU.fpuCompute(v.a, v.b, v.op);
            const ok = out.result === v.exp && out.flagZero === v.z && out.flagInf === v.i && out.flagNan === v.n;
            if (ok) passed++;

            const row = document.createElement('div');
            row.className = 'test-line ' + (ok ? 'ok' : 'bad');
            const gotHex = '0x' + out.result.toString(16).toUpperCase().padStart(4, '0');
            const expHex = '0x' + v.exp.toString(16).toUpperCase().padStart(4, '0');
            row.innerHTML = `<span>${ok ? 'PASS' : 'FAIL'}: ${v.label}</span><span>${gotHex}${ok ? '' : ' (exp ' + expHex + ')'}</span>`;
            container.appendChild(row);
        });

        const summary = document.getElementById('test-summary');
        const total = FPU.TB_VECTORS.length;
        summary.textContent = `${passed} / ${total} vectors passed` + (passed === total ? '!' : ' — mismatch found!');
        summary.className = 'test-summary ' + (passed === total ? 'pass' : 'fail');
    }

    function bindEvents() {
        document.getElementById('btn-l').addEventListener('click', () => {
            state.regA = state.sw;
            state.dispSrc = 'A';
            render();
        });
        document.getElementById('btn-r').addEventListener('click', () => {
            state.regB = state.sw;
            state.dispSrc = 'B';
            render();
        });
        document.getElementById('btn-u').addEventListener('click', () => {
            state.opSel = (state.opSel + 1) & 3;
            render();
        });
        document.getElementById('btn-c').addEventListener('click', computeNow);
        document.getElementById('btn-reset').addEventListener('click', runReset);

        document.getElementById('btn-dec-to-sw').addEventListener('click', () => {
            state.sw = FPU.decimalToFp16(document.getElementById('dec-input').value);
            render();
        });
        document.getElementById('btn-dec-to-a').addEventListener('click', () => {
            state.sw = FPU.decimalToFp16(document.getElementById('dec-input').value);
            state.regA = state.sw;
            state.dispSrc = 'A';
            render();
        });
        document.getElementById('btn-dec-to-b').addEventListener('click', () => {
            state.sw = FPU.decimalToFp16(document.getElementById('dec-input').value);
            state.regB = state.sw;
            state.dispSrc = 'B';
            render();
        });

        document.querySelectorAll('.preset-btn').forEach((btn) => {
            btn.addEventListener('click', () => {
                state.regA = parseInt(btn.dataset.a, 16);
                state.regB = parseInt(btn.dataset.b, 16);
                state.opSel = parseInt(btn.dataset.op, 10);
                state.sw = state.regB;
                computeNow();
            });
        });

        document.getElementById('btn-run-tests').addEventListener('click', runSelfCheck);
    }

    buildUI();
    bindEvents();
    // Initialize with the classic 1.5 + 1.5 = 3.0 demo loaded
    state.sw = 0x3F00;
    state.regA = 0x3F00;
    state.regB = 0x3F00;
    state.opSel = 0;
    computeNow();
})();
