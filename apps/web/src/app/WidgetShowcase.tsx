'use client';

import type { JSX } from 'react';
import { useId, useState } from 'react';

import { getCopy } from './i18n';
import type { Locale } from './site';

// Cloud, lake and shoreline sampled from Lago di Braies, with lighter paper for contrast.
const palettes = [
    ['#29343E', '#CED7D8'],
    ['#213C33', '#C6D8CE'],
    ['#454033', '#E5DAC0'],
] as const;

// Map the ink and paper in each original capture to the two chosen colors. Paint has a third tone,
// isolated by the difference between red and green.
function inkMatrix(style: number, ink: string, paper: string): string {
    const [black, white] = [
        [0, 192],
        [28, 255],
    ][style];
    const rows = [1, 3, 5].map((offset) => {
        const dark = Number.parseInt(ink.slice(offset, offset + 2), 16);
        const light = Number.parseInt(paper.slice(offset, offset + 2), 16);
        const gain = (light - dark) / (white - black);
        const paint = style === 1 ? ((light - dark) * 0.3) / 77 : 0;
        const red = gain - (paint * 201) / 227;
        return [red, paint, 0, 0, (dark - black * (red + paint)) / 255].join(
            ' '
        );
    });
    return [...rows, '0 0 0 1 0'].join(' ');
}

export function WidgetSample({
    locale,
    style,
    ink,
    paper,
    label,
    className,
}: {
    readonly locale: Locale;
    readonly style: number;
    readonly ink: string;
    readonly paper: string;
    readonly label: string;
    readonly className?: string;
}): JSX.Element {
    const current = getCopy(locale).pages.home.showcase.options[style];
    const minimal = !('src' in current);
    const id = useId();
    const filterId = `ink-${id}`;
    const edgeId = `edge-${id}`;
    return (
        <svg
            aria-label={label}
            className={className}
            role='img'
            viewBox='0 0 1040 490'
        >
            <defs>
                {!minimal && (
                    <filter colorInterpolationFilters='sRGB' id={filterId}>
                        <feColorMatrix values={inkMatrix(style, ink, paper)} />
                    </filter>
                )}
                <clipPath id={edgeId}>
                    <rect height='490' rx='80' width='1040' />
                </clipPath>
            </defs>
            <g clipPath={`url(#${edgeId})`}>
                <rect fill={paper} height='490' width='1040' />
                {minimal ? (
                    // Code39BarcodeView sample /AB12345, including 10-unit quiet zones and 12%
                    // vertical margins.
                    <svg
                        height='76%'
                        preserveAspectRatio='none'
                        viewBox='0 0 179 1'
                        width='100%'
                        y='12%'
                    >
                        <path
                            d='M10 0h1v1h-1ZM14 0h1v1h-1ZM16 0h3v1h-3ZM20 0h3v1h-3ZM24 0h1v1h-1ZM26 0h1v1h-1ZM30 0h1v1h-1ZM34 0h1v1h-1ZM36 0h1v1h-1ZM40 0h1v1h-1ZM42 0h3v1h-3ZM46 0h1v1h-1ZM48 0h1v1h-1ZM52 0h1v1h-1ZM54 0h3v1h-3ZM58 0h1v1h-1ZM60 0h3v1h-3ZM64 0h1v1h-1ZM68 0h1v1h-1ZM70 0h3v1h-3ZM74 0h3v1h-3ZM78 0h1v1h-1ZM82 0h1v1h-1ZM84 0h1v1h-1ZM86 0h3v1h-3ZM90 0h1v1h-1ZM92 0h3v1h-3ZM98 0h1v1h-1ZM100 0h1v1h-1ZM102 0h3v1h-3ZM106 0h3v1h-3ZM110 0h3v1h-3ZM116 0h1v1h-1ZM118 0h1v1h-1ZM120 0h1v1h-1ZM122 0h1v1h-1ZM124 0h1v1h-1ZM128 0h3v1h-3ZM132 0h1v1h-1ZM134 0h3v1h-3ZM138 0h3v1h-3ZM142 0h1v1h-1ZM146 0h3v1h-3ZM150 0h1v1h-1ZM152 0h1v1h-1ZM154 0h1v1h-1ZM158 0h1v1h-1ZM160 0h3v1h-3ZM164 0h3v1h-3ZM168 0h1v1h-1Z'
                            fill={ink}
                        />
                    </svg>
                ) : (
                    <image
                        filter={`url(#${filterId})`}
                        height='654'
                        href={current.src}
                        width='1140'
                        x='-50'
                        y='-87'
                    />
                )}
            </g>
        </svg>
    );
}

export function WidgetShowcase({
    locale,
}: {
    readonly locale: Locale;
}): JSX.Element {
    const copy = getCopy(locale).pages.home.showcase;
    const [style, setStyle] = useState(0);
    const [tone, setTone] = useState(1);
    const [ink, paper] = palettes[tone];
    const current = copy.options[style];
    return (
        <aside aria-label={copy.label} className='studio'>
            <div className='studio__print'>
                <WidgetSample
                    className='studio__widget'
                    ink={ink}
                    label={`${current.label} · ${copy.names[tone]}`}
                    locale={locale}
                    paper={paper}
                    style={style}
                />
            </div>
            <div className='studio__controls'>
                <div
                    aria-label={copy.label}
                    className='studio__styles'
                    role='group'
                >
                    {copy.options.map((option, index) => (
                        <button
                            aria-pressed={style === index}
                            key={option.label}
                            onClick={() => {
                                setStyle(index);
                            }}
                            type='button'
                        >
                            {option.label}
                        </button>
                    ))}
                </div>
                <div
                    aria-label={copy.colors}
                    className='studio__paints'
                    role='group'
                >
                    {palettes.map(([bar, base], index) => (
                        <button
                            aria-label={copy.names[index]}
                            aria-pressed={tone === index}
                            key={bar}
                            onClick={() => {
                                setTone(index);
                            }}
                            title={copy.names[index]}
                            type='button'
                        >
                            <span
                                style={{
                                    backgroundImage: `linear-gradient(120deg, ${
                                        base
                                    } 58%, ${bar} 58%)`,
                                }}
                            />
                        </button>
                    ))}
                </div>
            </div>
        </aside>
    );
}
