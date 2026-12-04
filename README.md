This is the ``plugin_template`` repository to help plugin writers get started and write their own plugin for [Pulp Project 3.0+](https://pypi.python.org/pypi/pulpcore/).

# Plugin Writing Walkthrough

If you are planning on writing a new Pulp plugin, but have no idea what you're doing you've come to the right place.
The purpose of this guide is to walk you through, step by step, the Pulp plugin creation process.

This guide specifically details *how* you write a new content plugin.

# Generate a plugin template config for a new Pulp plugin

The first step is to create a `template_config.yml` for your new plugin. This file contains settings used by the `./plugin-template` command when generating new plugins and for future updates. 

0. Install [uv](https://docs.astral.sh/uv/getting-started/installation/) and use Python 3.11 or newer.

1. Clone this repository

   ```bash
   git clone https://github.com/pulp/plugin_template.git
   cd plugin_template
   ```

2. Run the provided `--generate-config` command:

   ```bash
   uv run --script ./plugin-template --generate-config --plugin-app-label <label> PLUGIN_NAME
   ```

   **NOTE** : The `plugin-app-label` should identify the content type which you would like to support, e.g. `rubygem` or `maven`. The `PLUGIN_NAME` is usually `pulp_` prepended to the `--plugin-app-label`, e.g. `pulp_maven`.

The first time this command is run, a new directory by the name of PLUGIN_NAME is created inside the parent directory of the `plugin_template` directory. You can change the directory the plugin is placed in with `--plugin-root-dir`. The `template_config.yml` is written to the root of this new directory. It is filled with default values for various aspects of the plugin scaffolding. You can edit them according to your needs to control subsequent calls to `plugin-template`.

Check out the configuration section for the list of available settings to configure.

# Bootstrap a new Pulp plugin

The next step is to bootstrap the plugin. This will create a functional but useless plugin, with minimal code and tests.

1. Run the `plugin-template --bootstrap` command. This will create a skeleton for your plugin. It will contain a `pyproject.toml`, expected plugin layout and stubs for necessary classes, methods, and tests.

   ```bash
   uv run --script ./plugin-template --bootstrap PLUGIN_NAME
   ```

2. Open `pyproject.toml` and edit the `authors` field and `[project.urls]` section.

  **Note** : Regenerating the *bootstrap* section at a later time will reset all files to their original state, which is almost always not intended.

# Setup your Developer Environment

With the newly generated files is a getting started guide at `docs/tutorials/getting-started.md`. In this doc is the instructions for setting up our developer environment tool, [the OCI env](https://github.com/pulp/oci_env/), and testing that Pulp can start with your new plugin.

# Customize your Plugin's Behavior

Now that you have your new plugin and developer environment setup, it is time to start writing code.

First, it is helpful to look at the [overview](https://pulpproject.org/pulpcore/docs/dev/learn/plugin-concepts/) of Pulp Models to understand how Pulp fits these pieces together.

Bootstrapping created various new endpoints (e.g. remote, repository and content). Additional information should be added to these to tell Pulp how to handle your content.

For each of these endpoints, the bootstrap has created a `model`, a `serializer` and a `viewset`.
The [model](https://docs.djangoproject.com/en/5.2/topics/db/models/) is how the data is stored in the database.
The [serializer](http://www.django-rest-framework.org/api-guide/serializers/) converts complex data to easily parsable types (XML, JSON).
The [viewset](http://www.django-rest-framework.org/api-guide/viewsets/) provides the handlers to serve/receive the serialized data.

Always subclass the relevant model, serializer, and viewset from the `pulpcore.plugin` namespace. Pulp provides custom behavior for these, and although implementation details are located in `pulpcore.app`, plugins should always use `pulpcore.plugin` instead, since `pulpcore.plugin` gurantees the plugin API semantic versioning

## Content

The first model you will want to spend time modifying is the Content model, located in the `PLUGIN_NAME/app/models.py` file. Add any fields that correspond to the metadata of your content, the could be the project name, the author name, or any other type of metadata.

The `TYPE` class attribute is used to define the content subtype, it'll appear in the URL of the content endpoints/HREF as `pulp/api/v3/content/APP_LABEL/TYPE/`. Each content type should have a `_pulp_domain` relation so that the same content can live in multiple domains. Here is an example for a plugin named `pulp_foo`:

```python
from django.db import models
from pulpcore.plugin.models import Content
from pulpcore.plugin.util import get_domain_pk

class FooContent(Content):
    TYPE = "foo"

    filename = models.TextField(blank=False)
    _pulp_domain = models.ForeignKey("core.Domain", default=get_domain_pk, on_delete=models.PROTECT)

    class Meta:
        default_related_name = "%(app_label)s_%(model_name)s"
        unique_together = ("filename", "_pulp_domain")
```

After adding the model, you can generate the migration with:

```bash
oci-env pulpcore-manager makemigrations {{ plugin_app_label }}
```

Afterwards you should edit the model's serializer located in `PLUGIN_NAME/app/serializers.py` and add any field you want to expose to the user. Then go and edit the model's viewset in `PLUGIN_NAME/app/viewsets.py` to add filters for list endpoint and choose the upload behavior.

## Remote

Remotes provide metadata about how content should be downloaded into Pulp, such as the URL of the remote source, the download policy, and some authentication settings. The base `Remote` class provided by Pulp Platform provides support for concurrent downloading of remote content.

## Repository

A Repository knows the specifics of which Content it supports and defines how to create new RepositoryVersions. It is also responsible for validating that those RepositoryVersions are valid.

It is important to set the `CONTENT_TYPES` and `REMOTE_TYPES` class fields on the Repository so that Pulp knows what content the repository can store and which remotes can attach to the repository.

Finally, the generated Repository ViewSet contains a sync action stub that will allow users to dispatch a task to sync content from a remote into the repository. The sync task is only partially generated in `PLUGIN_NAME/app/tasks/synchronizing.py` and requires further input. Open the file and follow the linked sync docs to finish the code for the task.

# Write Tests for your Plugin

The next step is to add some tests to your plugin. There are two types of tests used in Pulp:

    * Unittests are meant to test the interface of a specific unit utilizing a test database.
    * Functional tests are meant to test certain workflows utilizing a running instance of pulp.

## Unit Tests

New code you added is encouraged to have basic unit tests that demonstrate that units (function, method or class instance) are working correctly.

The unit tests for your plugin live in `PLUGIN_NAME/tests/unit/`.

## Functional Tests

Functional tests verify a specific feature. In general functional tests tend to answer the question "As an user can I do this?"

It is highly encouraged to accompany new features with functional tests, they should live in `PLUGIN_NAME/tests/functional/api/`.

See the [`pulp-file` functional tests](https://github.com/pulp/pulpcore/tree/main/pulp_file/tests/functional) for examples and the [OCI Env test guide](https://pulpproject.org/oci_env/docs/dev/guides/run-tests/) for how to run them in your dev environment.

# Add CI configuration to your Pulp plugin

After adding tests you should next add Github Actions workflows and scripts for continuous integration. These are highly recommended, as they will make continuous verification of your plugin's functionality much easier.

1. Run the `./plugin-template --github` command to generate the CI config based on the settings in `template_config.yml`.

```bash
uv run --script ./plugin-template --github PLUGIN_NAME
```

Running the command again will update the plugin with the latest Github Actions CI configuration provided by the plugin-template.

# Add Documentation to your Pulp plugin

Finally you should add documentation for users and devlopers of your new plugin! Pulp has a dedicated documentation tool that aggregates docs from subscribed plugins and handles its publishing.

To learn more about how it works and how to include your plugin, check out [pulp-docs documentation](https://pulpproject.org/pulp-docs/docs/dev/).

# A Plugin Completeness Checklist

- [ ] Plugin django app is defined using PulpAppConfig as a parent
- [ ] Plugin entry point is defined
- [ ] Necessary models/serializers/viewsets are defined. At a minimum:
    - [ ] models for plugin content type, repository, remote
    - [ ] serializers for plugin content type, repository, remote
    - [ ] viewset for plugin content type, repository, remote
- [ ] Database migrations are generated and committed
- [ ] Errors are handled according to Pulp conventions
- [ ] Docs for plugin are available (any location and format preferred and provided by plugin writer)

# Configuration reference

## Plugin and releases

```bash
  plugin_name           The name of the GitHub repository and general name of the plugin.

  plugin_app_label      The Django app label. If plugin is named 'pulp_test', then this is 'test'.

  plugin_default_branch The default branch in your plugin repo, defaults to 'main'.

  plugins               List of dictionaries with `app_label` and `name` as keys. One entry per
                        plugin resident in this repository.

  github_org            The Github organization to use for the plugin.

  latest_release_branch A pointer to the currently latest release branch (this is automatically
                        updated).

  supported_release_branches
                        Specify the release branches that should receive regular CI updates.

  release_user          The GitHub user that is associated with the RELEASE_TOKEN secret on GitHub.
                        The username and token are used to push the Changelog and version bump commits
                        created by the release workflow. The default is 'pulpbot'.

  release_email         The email address associated with the release_user.

  deploy_to_pypi        Include a Github Actions job that publishes builds to PyPI.

  deploy_client_to_pypi Include a Github Actions job that publishes a client library to PyPI.

                        This job uses the OpenAPI schema for the plugin to generate a Python
                        client library using openapi-generator-cli.

  deploy_client_to_rubygems
                        Include a Github Actions job that publishes a client library to RubyGems.org.

```

## Checks and test scenarios

```bash
  check_commit_message  Include inspection of commit message for a reference to an issue in
                        GitHub and for a changelog fragment.
            
  check_manifest        Runs check-manifest to see if any files that were unintentionally left out
                        of MANIFEST.in. For more info, see https://pypi.org/project/check-manifest/.

  check_stray_pulpcore_imports
                        Check that plugins are importing from pulpcore.plugin and not pulpcore directly.

  core_import_allowed   A list of string patterns to be allowed to import from pulpcore explicitly.

  lint_ignore           List of paths to exclude from Ruff.

  lint_requirements     Boolean (defaults True), checks dependency declarations in `pyproject.toml`

  parallel_test_workers Run tests in parallel using `pytest-xdist` with N parallel runners. This
                        settings specifies N. By default it is 8.

  test_azure            Include azure job for running tests using [azurite](https://github.com/Azure/Azurite)
                        to emulate Azure.

  test_gcp              Include gcp job for running tests using [fake-gcs-server](https://github.com/fsouza/fake-gcs-server)
                        to emulate GCP.

  test_lowerbounds      Include lowerbounds job for running tests using lower bounds found in requirements.txt.

  test_s3               Include s3 job for running tests using [rustfs](https://github.com/rustfs/rustfs)
                        to emulate S3.

  test_performance      Include a nightly job that runs a script to test performance. If using a
                        list, a separate job will run a specific performance test file for each
                        entry in the list. Otherwise, all performance tests will be run together.

  test_cli              Run the pulp-cli tests as part of the CI tests.

  cli_package           The name of the plugins cli package, if it exists

  cli_repo              The GitHub repo where the plugins cli package lives.

  test_deprecations     Check the Pulp logs for any deprecation warnings after tests.

  pulp_settings         A dictionary of settings that the plugin tests require to be set.

  pulp_settings_<scenario>
                        A dictionary of settings that the plugin <scenario> tests can set
                        additionally. `<scenario>` is one of "azure", "s3", "gcp".

  pulp_env              A dictionary of ENV variables used globally by all runners. The variables
                        are translated to separate ENV layers in Containerfile configuring the base
                        Pulp image.

  pulp_env_<scenario>
                        A dictionary of ENV variables that will be translated to separate ENV
                        layers in Containerfile configuring the base Pulp image. `<scenario>` is one
                        of "azure", "s3", "gcp".

  disabled_redis_runners
                        A list of test runners that should have the Redis service disabled. By
                        default, all runners execute tests with the Redis service enabled. The list
                        can be adjusted by specifying the names of runners (e.g., [s3, azure]).
  
```

## CI environment

```bash
  ci_trigger            Value for the `on` clause on workflow/ci.yml (push, pull_request, etc...)
  
  ci_env                Environment variables to set for the CI build.

  ci_base_image         The base image used to build the ephemeral test Pulp instance

  sync_ci               Enables a weekly workflow to update the CI files.

  docker_fixtures       In Github Actions, use the pulp-fixtures docker container to serve up
                        fixtures instead of using fedorapeople.org.

  extra_files           A list of extra test files that should be included on the test Pulp image.

  os_required_packages  A list of packages to be installed on the host OS (Ubuntu) in the build
                        step.

  stalebot              A boolean that indicates whether to use stalebot or not.

  stalebot_days_until_stale
                        The number of days of inactivity before an Issue or Pull Request becomes stale.

  stalebot_days_until_close
                        The number of days of inactivity before an Issue or Pull Request with the stale
                        label is closed.

  stalebot_limit_to_pulls
                        Boolean whether stalebot can apply to issues as well.
```