import { readFileSync, statSync } from 'node:fs';

import {
    command,
    output,
    publicationNotes,
    readCandidate,
    verify,
} from './core';
import { required } from './stores';

const candidate = readCandidate();
const sha = required('RELEASE_SOURCE_SHA');
for (const platform of candidate.platforms) {
    const directory = `release-artifacts/${platform}`;
    const manifest = verify(directory, platform, sha);
    publicationNotes(directory);
    if (platform === 'ios') {
        command([
            'python3',
            'scripts/release/verify-ipa.py',
            `${directory}/ColorInvo.ipa`,
            manifest.version,
            manifest.buildNumber,
        ]);
    }
    if (platform === 'android') {
        if (statSync(`${directory}/app-release.aab`).size === 0)
            throw new Error('Android bundle is empty.');
        const bundle = JSON.parse(
            readFileSync(`${directory}/release-manifest.json`, 'utf8')
        );
        if (
            bundle.commit !== sha ||
            bundle.versionName !== manifest.version ||
            String(bundle.versionCode) !== manifest.buildNumber ||
            bundle.sha256 !== manifest.files['app-release.aab'] ||
            bundle.package !== 'dev.hsichen.colorinvo'
        )
            throw new Error('Android bundle provenance mismatch.');
    }

}
for (const platform of ['ios', 'android'])
    output(
        platform,
        String(candidate.platforms.includes(platform as 'ios' | 'android'))
    );
