import { existsSync } from 'node:fs';
import { command, output, readCandidate, type Platform } from './core';

export function route(
    platforms: Platform[],
    published: boolean,
    prepared: boolean,
    subject: string
) {
    if (prepared) return 'prepared';
    if (
        subject.includes('[skip testflight]') ||
        published ||
        platforms.length !== 1 ||
        platforms[0] !== 'ios'
    )
        return 'skip';
    return 'testflight';
}

if (import.meta.main) {
    const before = process.env.BEFORE_SHA;
    if (!before) {
        output('route', 'prepared');
    } else if (!existsSync('release/candidate.json')) {
        output('route', 'skip');
    } else {
        const candidate = readCandidate();
        const prepared = !!command([
            'git',
            'diff',
            '--name-only',
            before,
            'HEAD',
            '--',
            'release/candidate.json',
        ]);
        const published = !!command([
            'git',
            'tag',
            '--list',
            'release/v' + candidate.version,
        ]);
        const choice = route(
            candidate.platforms,
            published,
            prepared,
            command(['git', 'log', '-1', '--format=%s'])
        );
        if (choice === 'testflight') {
            // The preparation pins the version. The sealed manifest pins this merge's binary.
            command([
                'git',
                'merge-base',
                '--is-ancestor',
                candidate.changesThroughSha,
                'HEAD',
            ]);
        }
        output('route', choice);
    }
}
