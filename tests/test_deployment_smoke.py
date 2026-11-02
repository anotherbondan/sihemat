import argparse
import importlib.util
import io
import json
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location('smoke', ROOT / 'scripts/smoke_deployment.py')
smoke = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(smoke)


class Reply(io.BytesIO):
    def __init__(self, payload, status=200):
        super().__init__(json.dumps(payload).encode())
        self.status = status


class DeploymentSmoke(unittest.TestCase):
    def test_accepts_only_https_origins_without_private_or_ambiguous_parts(self):
        self.assertEqual(smoke.base_url('https://example.invalid/'), 'https://example.invalid')
        for value in ('http://example.invalid', 'https://user:private@example.invalid',
                      'https://example.invalid/path', 'https://example.invalid?token=private',
                      'https://example.invalid#fragment', 'https://'):
            with self.subTest(value=value), self.assertRaises(argparse.ArgumentTypeError):
                smoke.base_url(value)

    @patch.object(smoke, 'build_opener')
    def test_wrong_or_redirected_status_and_missing_dependency_are_failures(self, opener):
        for response in (Reply({'status': 'ready'}, 302), Reply({'status': 'not_ready'}, 503),
                         Reply({'status': 'ready', 'dependencies': {'redis': 'down'}}, 200)):
            opener.return_value.open.return_value = response
            with self.assertRaises(ValueError):
                smoke.probe('https://example.invalid', '/health', 200,
                            {'status': 'ready', 'dependencies': {'redis': 'up'}})

    @patch.object(smoke, 'build_opener')
    def test_expected_auth_error_is_read_from_http_error(self, opener):
        opener.return_value.open.side_effect = HTTPError(
            'https://example.invalid', 401, 'Unauthorized', {},
            io.BytesIO(b'{"error":{"code":"UNAUTHENTICATED"}}'))
        smoke.probe('https://example.invalid', '/profile', 401)

    @patch.object(smoke, 'build_opener')
    def test_unprotected_domain_route_is_rejected(self, opener):
        opener.return_value.open.return_value = Reply({'private': 'never printed'})
        with self.assertRaises(ValueError):
            smoke.probe('https://example.invalid', '/profile', 401)

    @patch.object(smoke, 'build_opener')
    def test_main_reports_failure_without_printing_response_or_exception(self, opener):
        opener.return_value.open.side_effect = ValueError('private-provider-message')
        output = io.StringIO()
        with patch('sys.argv', ['smoke', '--base-url', 'https://example.invalid']), \
                patch('sys.stdout', output), self.assertRaises(SystemExit) as error:
            smoke.main()
        self.assertEqual(error.exception.code, 1)
        self.assertNotIn('private', output.getvalue())
        self.assertEqual(output.getvalue().count('FAIL:'), 4)


if __name__ == '__main__':
    unittest.main()
