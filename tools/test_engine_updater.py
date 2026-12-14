import subprocess
import tempfile
import unittest
from unittest.mock import patch
from pathlib import Path
import engine_updater as m

class UpdaterTests(unittest.TestCase):
    def test_versions(self):
        self.assertLess(m.version('v0.14.0'), m.version('v0.15.0'))
        for t in ('main', 'v0.14.0-rc', '../x', 'v0.01.0'):
            with self.assertRaises(ValueError):
                m.version(t)

    def test_pins(self):
        x=m.config()
        self.assertEqual(set(x['engines']),set(m.ENGINES))
        for n,c in x['engines'].items():
            self.assertTrue(c['repo'].endswith('/'+n+'.git'))
            self.assertEqual(40,len(c['commit']))

    def test_reject_untracked_compiler_input(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            subprocess.run(['git','init','--quiet',str(folder)],check=True)
            self.assertTrue(m.clean_source(folder))
            (folder/'ARTOFFICECRAFT_SOURCE_ATTESTATION.json').write_text('{}')
            self.assertTrue(m.clean_source(folder))
            (folder/'build.rs').write_text('fn main() {}')
            self.assertFalse(m.clean_source(folder))

    def test_interrupted_clone_retries_only_that_engine_in_a_clean_directory(self):
        pin = m.config()['engines']['wordcraft']
        attempts = []
        def run(cmd, **kwargs):
            if cmd[1] == 'ls-remote':
                return subprocess.CompletedProcess(cmd, 0, pin['commit'] + ' refs/tags/' + pin['tag'], '')
            if cmd[1] == 'rev-parse':
                return subprocess.CompletedProcess(cmd, 0, pin['commit'], '')
            self.assertEqual(cmd[1], 'clone')
            folder = Path(cmd[-1])
            self.assertFalse(any(folder.iterdir()))
            attempts.append(folder)
            if len(attempts) == 1:
                (folder / 'partial').touch()
                return subprocess.CompletedProcess(cmd, 128, '', 'fatal: Empty reply from server')
            (folder / 'Cargo.toml').write_text(f'[workspace.package]\nversion = "{pin["tag"][1:]}"\n')
            return subprocess.CompletedProcess(cmd, 0, '', '')
        with tempfile.TemporaryDirectory() as tmp, patch.object(m, 'STAGED', Path(tmp)), \
                patch.object(m.subprocess, 'run', side_effect=run), patch.object(m.time, 'sleep') as sleep:
            m.stage_one('wordcraft', pin['tag'])
            sleep.assert_called_once_with(3)
            self.assertEqual(len(attempts), 2)
            self.assertFalse(attempts[0].exists())
            self.assertEqual(len(list((Path(tmp) / 'wordcraft').iterdir())), 1)

    def test_retry_is_bounded_and_never_retries_changed_pins(self):
        pin = m.config()['engines']['wordcraft']
        with patch.object(m, 'remote_commit', side_effect=ConnectionError('offline')) as remote, \
                patch.object(m.time, 'sleep') as sleep:
            with self.assertRaises(ConnectionError):
                m.stage_one('wordcraft', pin['tag'])
            self.assertEqual(remote.call_count, 3)
            self.assertEqual(sleep.call_count, 2)
        with patch.object(m, 'remote_commit', return_value='0' * 40) as remote:
            with self.assertRaisesRegex(RuntimeError, 'Pinned tag moved'):
                m.stage_one('wordcraft', pin['tag'])
            self.assertEqual(remote.call_count, 1)

    def test_cargo_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            (folder/'Cargo.toml').write_text('[workspace.package]\\nversion = "0.15.0"\\n'.replace('\\n','\n'),encoding='utf-8')
            m.cargo_valid(folder,'v0.15.0')
            with self.assertRaises(RuntimeError):m.cargo_valid(folder,'v0.14.0')

if __name__=='__main__':
    unittest.main()
