'use client';

import type { JSX } from 'react';
import { useState } from 'react';

import { getCopy } from './i18n';
import type { Locale } from './site';
import { WidgetSample } from './WidgetShowcase';

// Match BarcodePalette's red-light approximation. This is guidance, not a scan test.
function colorWarning(ink: string, paper: string) {
    const [red, green, blue] = [1, 3, 5].map(
        (offset) => Number.parseInt(ink.slice(offset, offset + 2), 16) / 255
    );
    const background = Number.parseInt(paper.slice(1, 3), 16) / 255;
    const chroma = red - Math.min(green, blue);
    if (red >= Math.max(green, blue) && chroma > 0.12 && red > 0.18) {
        const hue = (60 * (green - blue)) / chroma;
        if (hue >= -20 && hue <= 40) {
            return 'red';
        }
    }
    if (background < 0.7) {
        return 'light';
    }
    if (background - red < 0.7) {
        return 'contrast';
    }
    return undefined;
}

export function PaletteDemo({
    locale,
}: {
    readonly locale: Locale;
}): JSX.Element {
    const copy = getCopy(locale).pages.home.mixer;
    const [ink, setInk] = useState('#312937');
    const [paper, setPaper] = useState('#ffdfd6');
    const [photo, setPhoto] = useState(true);
    const warning = colorWarning(ink, paper);
    return (
        <section aria-labelledby='colors' className='homeSection'>
            <div className='featureBlock mixer'>
                <div
                    className='studio__print mixer__preview'
                    data-photo={photo}
                >
                    <WidgetSample
                        className='mixer__sample'
                        ink={ink}
                        label={copy.sample}
                        locale={locale}
                        paper={paper}
                        style={1}
                    />
                </div>
                <div className='mixer__tools'>
                    <h2 id='colors'>{copy.title}</h2>
                    <div className='mixer__fields'>
                        <label>
                            <input
                                onChange={(event) => {
                                    setPaper(event.target.value);
                                }}
                                type='color'
                                value={paper}
                            />
                            {copy.paper}
                        </label>
                        <label>
                            <input
                                onChange={(event) => {
                                    setInk(event.target.value);
                                }}
                                type='color'
                                value={ink}
                            />
                            {copy.ink}
                        </label>
                    </div>
                    <div className='mixer__actions'>
                        <label className='mixer__toggle'>
                            <input
                                checked={photo}
                                onChange={(event) => {
                                    setPhoto(event.target.checked);
                                }}
                                type='checkbox'
                            />
                            {copy.photo}
                        </label>

                        <button
                            onClick={() => {
                                setInk('#000000');
                                setPaper('#ffffff');
                            }}
                            type='button'
                        >
                            {copy.classic}
                        </button>
                    </div>
                    <p role='status'>
                        {warning === undefined ? '' : copy[warning]}
                    </p>
                </div>
            </div>
        </section>
    );
}
