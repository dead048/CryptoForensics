# Contributing

Use a branch per change. Use the test database with synthetic fixtures. Never attach real incident records, keys, case exports or login tokens to a change.

Run the checks in README.md. Format the web client with Prettier. Keep changes to Bitcoin parsing, acquisition, inference, UI and reports in their respective modules. Require a contract fixture and error-path test for each new adapter. Increment the rule and model identifiers for behavior changes. Keep replay fixtures for previous versions.

Prefer additive, reversible migrations. Index by organization and case before adding broad queries. Test with unrelated tenants, an unassigned analyst, a locked case, a sealed report and empty sources. Review export data selection and custody implications. Require independent review before release.
