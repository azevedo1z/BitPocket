// Copies of the `test/fixtures/` payloads the sign-in to approve flow
// serves. A device cannot read the host's files, so the integration test
// carries them. `test/support/embedded_fixtures_test.dart` fails when a
// copy and its file differ.

const embeddedFixtures = <String, String>{
  'user': '''
{
  "type": "user",
  "uuid": "{11111111-1111-4111-8111-111111111111}",
  "account_id": "000000:00000000-0000-4000-8000-000000000001",
  "display_name": "Test Reviewer",
  "nickname": "test-reviewer",
  "account_status": "active",
  "has_2fa_enabled": null,
  "is_staff": false,
  "created_on": "2020-01-01T00:00:00.000000+00:00",
  "location": null,
  "username": "test-reviewer",
  "links": {}
}''',
  'user_workspaces': '''
{
  "pagelen": 25,
  "size": 2,
  "page": 1,
  "values": [
    {
      "type": "workspace_membership",
      "administrator": false,
      "workspace": {
        "type": "workspace_base",
        "uuid": "{aaaaaaaa-0000-4000-8000-000000000001}",
        "slug": "acme",
        "links": {}
      }
    },
    {
      "type": "workspace_membership",
      "administrator": true,
      "workspace": {
        "type": "workspace_base",
        "uuid": "{aaaaaaaa-0000-4000-8000-000000000002}",
        "slug": "globex",
        "links": {}
      }
    }
  ]
}''',
  'repositories_acme': '''
{
  "next": "https://api.bitbucket.org/2.0/repositories/acme?fields=next%2Cvalues.name%2Cvalues.full_name%2Cvalues.workspace.name&page=2&pagelen=100",
  "values": [
    {
      "name": "Web App",
      "full_name": "acme/web-app",
      "workspace": {
        "name": "Acme"
      }
    },
    {
      "name": "API",
      "full_name": "acme/api",
      "workspace": {
        "name": "Acme"
      }
    }
  ]
}''',
  'repositories_acme_page2': '''
{
  "values": [
    {
      "name": "Docs",
      "full_name": "acme/docs",
      "workspace": {
        "name": "Acme"
      }
    }
  ]
}''',
  'repositories_globex': '''
{
  "values": [
    {
      "name": "Mobile",
      "full_name": "globex/mobile",
      "workspace": {
        "name": "Globex"
      }
    }
  ]
}''',
  'pullrequests_reviewing': '''
{
  "values": [
    {
      "id": 42,
      "title": "Add retry button to the error view",
      "updated_on": "2026-12-04T15:30:00.000000+00:00",
      "author": {
        "uuid": "{bbbbbbbb-0000-4000-8000-000000000001}",
        "display_name": "Ana Author"
      },
      "destination": {
        "repository": {
          "full_name": "acme/web-app"
        }
      },
      "participants": [
        {
          "user": {
            "uuid": "{bbbbbbbb-0000-4000-8000-000000000001}"
          },
          "state": null
        },
        {
          "user": {
            "uuid": "{11111111-1111-4111-8111-111111111111}"
          },
          "state": "approved"
        }
      ]
    },
    {
      "id": 40,
      "title": "Rename the settings keys",
      "updated_on": "2026-11-28T10:00:00.000000+00:00",
      "author": {
        "uuid": "{bbbbbbbb-0000-4000-8000-000000000002}",
        "display_name": "Bruno Builder"
      },
      "destination": {
        "repository": {
          "full_name": "acme/web-app"
        }
      },
      "participants": [
        {
          "user": {
            "uuid": "{11111111-1111-4111-8111-111111111111}"
          },
          "state": "changes_requested"
        }
      ]
    }
  ]
}''',
  'pullrequest_detail': r'''
{
  "id": 42,
  "title": "APP-12 Add retry button to the error view",
  "description": "Shows a retry button. Follow-up in OPS-3.",
  "state": "OPEN",
  "updated_on": "2026-12-04T15:30:00.000000+00:00",
  "author": {
    "uuid": "{bbbbbbbb-0000-4000-8000-000000000001}",
    "display_name": "Ana Author"
  },
  "source": {
    "branch": {
      "name": "feature/APP-12-retry"
    },
    "commit": {
      "hash": "aaaaaaaaaaaa1111111111111111111111111111"
    }
  },
  "destination": {
    "branch": {
      "name": "main"
    },
    "repository": {
      "full_name": "acme/web-app"
    },
    "commit": {
      "hash": "bbbbbbbbbbbb2222222222222222222222222222"
    }
  },
  "participants": [
    {
      "user": {
        "uuid": "{bbbbbbbb-0000-4000-8000-000000000001}",
        "display_name": "Ana Author"
      },
      "role": "PARTICIPANT",
      "state": null
    },
    {
      "user": {
        "uuid": "{11111111-1111-4111-8111-111111111111}",
        "display_name": "Test Reviewer"
      },
      "role": "REVIEWER",
      "state": null
    },
    {
      "user": {
        "uuid": "{bbbbbbbb-0000-4000-8000-000000000002}",
        "display_name": "Bruno Builder"
      },
      "role": "REVIEWER",
      "state": "approved"
    }
  ],
  "links": {
    "html": {
      "href": "https://bitbucket.org/acme/web-app/pull-requests/42"
    }
  },
  "rendered": {
    "title": {
      "html": "<p><a href=\"https://example.atlassian.net/browse/APP-12\" class=\"ap-connect-link\">APP-12</a> Add retry button to the error view</p>"
    },
    "description": {
      "html": "<p>Shows a retry button. Follow-up in OPS-3.</p>"
    }
  }
}''',
};
