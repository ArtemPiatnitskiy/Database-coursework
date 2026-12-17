def test_only_admin_history_is_exposed(validation_client):
    paths = validation_client.get("/openapi.json").json()["paths"]
    assert "/admin-assignments/history" in paths
    assert "/audit" not in paths
    assert "/projects/{project_id}/audit" not in paths
    for url in ("/audit", "/projects/1/audit"):
        assert validation_client.get(url).status_code == 404
