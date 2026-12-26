import { cpSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import {
    command,
    output,
    publicationNotes,
    readCandidate,
    readNotes,
    seal,
    verify,
    type Platform,
} from './core';
import {
    androidBuildNumber,
    apple,
    findBuild,
    iosBuildNumber,
    play,
    promotePlay,
    required,
    submitApple,
    testflight,
    uploadPlay,
    waitForBuild,
} from './stores';

const [operation, platform, directory = 'release-artifacts', value] =
    process.argv.slice(2);
const sourceSha =
    process.env.RELEASE_SOURCE_SHA || command(['git', 'rev-parse', 'HEAD']);
switch (operation) {
    case 'check': {
        const candidate = readCandidate();
        readNotes();
        if (candidate.platforms.includes('ios')) {
            const project = readFileSync(
                'apps/ios/ColorInvo.xcodeproj/project.pbxproj',
                'utf8'
            );
            const settings = [...project.matchAll(/MARKETING_VERSION = ([^;]+);/g)];
            if (!settings.length || settings.some((m) => m[1] !== candidate.version))
                throw new Error(
                    'Xcode marketing version missing or different from the release candidate.'
                );
            const spec = readFileSync('apps/ios/project.yml', 'utf8');
            const versions = [...spec.matchAll(/MARKETING_VERSION: ([^\n]+)/g)].map(m => m[1].trim());
            if (versions.length < 2 || versions.some(v => v !== candidate.version))
                throw new Error('XcodeGen marketing version differs from the candidate.');
        }
        output('version', candidate.version);
        for (const p of ['ios', 'android'])
            output(p, String(candidate.platforms.includes(p as Platform)));
        break;
    }
    case 'check-source': {
        const candidate = readCandidate();
        command(['git', 'merge-base', '--is-ancestor', candidate.changesThroughSha, sourceSha]);
        const changed = command(['git', 'diff', '--name-only', candidate.changesThroughSha, sourceSha]).split('\n').filter(Boolean);
        const allowed = new Set(['release/candidate.json','release/changes.md','release/notes/en-US.txt','release/notes/zh-TW.txt','apps/ios/project.yml','apps/ios/ColorInvo.xcodeproj/project.pbxproj']);
        if (changed.some(file => !allowed.has(file)))
            throw new Error('Main changed beyond the reviewed preparation; rebuild only from a newly reviewed preparation.');
        break;
    }
    case 'number': {
        if (!['ios', 'android'].includes(platform))
            throw new Error('Choose ios or android.');
        output(
            'number',
            platform === 'ios'
                ? await iosBuildNumber(apple())
                : await androidBuildNumber(await play())
        );
        break;
    }
    case 'seal': {
        if (!['ios', 'android'].includes(platform))
            throw new Error('Choose a release platform.');
        mkdirSync(directory, { recursive: true });
        cpSync('release/candidate.json', join(directory, 'candidate.json'));
        cpSync('release/notes', join(directory, 'notes'), { recursive: true });
        if (platform === 'ios')
            command([
                'python3',
                'scripts/release/verify-ipa.py',
                join(directory, 'ColorInvo.ipa'),
                readCandidate().version,
                value,
            ]);
        seal(directory, platform as Platform, sourceSha, value || '0');
        break;
    }
    case 'verify': {
        if (!['ios', 'android'].includes(platform))
            throw new Error('Choose a release platform.');
        const manifest = verify(directory, platform as Platform, sourceSha);
        output('version', manifest.version);
        output('number', manifest.buildNumber);
        break;
    }
    case 'distribute-ios': {
        const manifest = verify(directory, 'ios', sourceSha);
        const api = apple();
        if (!(await findBuild(api, manifest.version, manifest.buildNumber))) {
            const upload = Bun.spawnSync(['bash', 'scripts/ios-upload.sh'], {
                env: {
                    ...process.env,
                    IOS_IPA_PATH: join(directory, 'ColorInvo.ipa'),
                },
                stdout: 'inherit',
                stderr: 'inherit',
            });
            if (upload.exitCode !== 0)
                throw new Error(
                    'IPA upload failed. Retry this distribution job; the archive is preserved.'
                );
        }
        const build = await waitForBuild(
            api,
            manifest.version,
            manifest.buildNumber
        );
        await testflight(
            api,
            build,
            readNotes(join(directory, 'notes')),
            required('TESTFLIGHT_INTERNAL_GROUP_ID')
        );
        break;
    }
    case 'distribute-android': {
        const manifest = verify(directory, 'android', sourceSha);
        await uploadPlay(
            await play(),
            manifest.buildNumber,
            manifest.files['app-release.aab'],
            Bun.file(join(directory, 'app-release.aab')),
            readNotes(join(directory, 'notes'))
        );
        break;
    }
    case 'testflight': {
        const manifest = verify(directory, 'ios', sourceSha);
        const api = apple();
        const build = await waitForBuild(
            api,
            manifest.version,
            manifest.buildNumber
        );
        await testflight(
            api,
            build,
            readNotes(join(directory, 'notes')),
            required('TESTFLIGHT_INTERNAL_GROUP_ID')
        );
        console.log('Candidate distributed to the internal TestFlight group.');
        break;
    }
    case 'submit-ios': {
        const manifest = verify(directory, 'ios', sourceSha);
        const api = apple();
        const build = await findBuild(
            api,
            manifest.version,
            manifest.buildNumber
        );
        if (!build || build.attributes.processingState !== 'VALID')
            throw new Error('The candidate build is not processed and valid.');
        await submitApple(
            api,
            build,
            manifest.version,
            publicationNotes(directory)
        );
        console.log(
            'The tested candidate is submitted to App Review, with release after approval.'
        );
        break;
    }
    case 'promote-android': {
        const manifest = verify(directory, 'android', sourceSha);
        await promotePlay(
            await play(),
            manifest.buildNumber,
            publicationNotes(directory)
        );
        console.log(
            'The tested Android version is submitted to production, subject to Play review.'
        );
        break;
    }
    case 'validate-run': {
        if (!/^\d+$/.test(platform) || !/^\d+$/.test(directory))
            throw new Error('Choose a candidate run ID and attempt.');
        const repo = required('GITHUB_REPOSITORY');
        const run = JSON.parse(
            command(['gh', 'api', `repos/${repo}/actions/runs/${platform}`])
        );
        if (
            run.conclusion !== 'success' ||
            String(run.run_attempt) !== directory ||
            run.head_branch !== 'main' ||
            run.path !== '.github/workflows/release-candidate.yml' ||
            !['push', 'workflow_dispatch'].includes(run.event) ||
            run.repository.full_name !== repo ||
            !/^[a-f0-9]{40}$/.test(run.head_sha)
        )
            throw new Error(
                'Choose a successful main-branch Release candidate run from this repository.'
            );
        command([
            'git',
            'merge-base',
            '--is-ancestor',
            run.head_sha,
            'origin/main',
        ]);
        output('sha', run.head_sha);
        break;
    }
    case 'github-release': {
        const selected = readCandidate().platforms[0];
        const artifact = verify(join(directory, selected), selected, sourceSha);
        const tag = `release/v${artifact.version}`;
        const remoteTags = command([
            'git',
            'ls-remote',
            '--tags',
            'origin',
            `refs/tags/${tag}`,
            `refs/tags/${tag}^{}`,
        ]);
        if (remoteTags) {
            const refs = remoteTags
                .split('\n')
                .map((line) => line.split(/\s+/));
            const target = (refs.find(([, ref]) => ref.endsWith('^{}')) ||
                refs[0])[0];
            if (target !== sourceSha)
                throw new Error(
                    'Existing release tag has different provenance.'
                );
        }
        let existing: { targetCommitish: string; isDraft: boolean } | undefined;
        try {
            existing = JSON.parse(
                command([
                    'gh',
                    'release',
                    'view',
                    tag,
                    '--json',
                    'targetCommitish,isDraft',
                ])
            );
        } catch {
            /* A new delivery has no GitHub Release yet. */
        }
        if (existing) {
            if (existing.isDraft || existing.targetCommitish !== sourceSha)
                throw new Error(
                    'Existing GitHub Release has different provenance.'
                );
        } else {
            const notesPath = join(directory, 'release-notes.md');
            const notes = publicationNotes(join(directory, selected));
            const metadataSha = command(['git', 'rev-parse', 'HEAD']);
            writeFileSync(
                notesPath,
                `Source: ${sourceSha}\nMetadata: ${metadataSha}\n\n${Object.entries(
                    notes
                )
                    .map(([locale, text]) => `### ${locale}\n\n${text}`)
                    .join(
                        '\n\n'
                    )}\n\nStore submissions may still be awaiting review.\n`
            );
            command([
                'gh',
                'release',
                'create',
                tag,
                '--target',
                sourceSha,
                '--title',
                `ColorInvo ${artifact.version}`,
                '--notes-file',
                notesPath,
            ]);
        }
        break;
    }
    default:
        throw new Error(
            'Use check, number, seal, verify, testflight, submit-ios, validate-run or github-release.'
        );
}
