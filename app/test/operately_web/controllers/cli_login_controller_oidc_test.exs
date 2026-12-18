defmodule OperatelyWeb.CliLoginControllerOidcTest do
  use OperatelyWeb.ConnCase, async: false

  alias Operately.People.CliAuthSession

  setup do
    keys = [:allow_login_with_oidc, :oidc_issuer_url, :allow_login_with_google, :oidc_require_verified_email, :allow_signup_with_google, :allow_signup_with_oidc]
    saved = for key <- keys, do: {key, Application.fetch_env(:operately, key)}

    on_exit(fn ->
      Enum.each(saved, fn
        {key, {:ok, value}} -> Application.put_env(:operately, key, value)
        {key, :error} -> Application.delete_env(:operately, key)
      end)
    end)

    Application.put_env(:operately, :allow_login_with_oidc, true)
    Application.put_env(:operately, :oidc_issuer_url, "https://idp.example.localhost/app/")
    Application.put_env(:operately, :allow_login_with_google, false)
    Application.put_env(:operately, :oidc_require_verified_email, true)

    {:ok, session, _raw} = CliAuthSession.create_pending_google_session(:login)
    {:ok, session: session}
  end

  test "browser login goes to the OIDC provider when it is the only SSO method", ctx do
    conn = build_conn() |> init_test_session(%{}) |> get("/cli-login/#{ctx.session.id}")

    assert redirected_to(conn) =~ ~r{^/accounts/auth/oidc\?}
  end

  test "Google stays the default when both are enabled", ctx do
    Application.put_env(:operately, :allow_login_with_google, true)

    conn = build_conn() |> init_test_session(%{}) |> get("/cli-login/#{ctx.session.id}")

    assert redirected_to(conn) =~ ~r{^/accounts/auth/google\?}
  end

  test "the provider parameter selects OIDC", ctx do
    Application.put_env(:operately, :allow_login_with_google, true)

    conn = build_conn() |> init_test_session(%{}) |> get("/cli-login/#{ctx.session.id}?provider=oidc")

    assert redirected_to(conn) =~ ~r{^/accounts/auth/oidc\?}
  end

  test "signup uses the provider enabled for signup even if both can sign in" do
    Application.put_env(:operately, :allow_login_with_google, true)
    Application.put_env(:operately, :allow_signup_with_google, false)
    Application.put_env(:operately, :allow_signup_with_oidc, true)
    {:ok, session, _} = CliAuthSession.create_pending_google_session(:signup)
    conn = build_conn() |> init_test_session(%{}) |> get("/cli-login/#{session.id}")
    assert redirected_to(conn) =~ ~r{^/accounts/auth/oidc\?}
  end

  test "the terminal and identity stay unlinked until browser approval", ctx do
    account = Operately.PeopleFixtures.account_fixture(%{email: "cli@example.localhost"})
    page = approval_page(ctx.session, account)
    assert CliAuthSession.get_by_id(ctx.session.id).status == :pending
    refute linked_account()
    refute get_session(page, :account_token)
    refute get_session(page, :oidc_id_token)

    decide(page, "approve")
    assert %{status: :authenticated, account_id: id, auth_method: :oidc} = CliAuthSession.get_by_id(ctx.session.id)
    assert id == account.id
    assert linked_account().id == account.id
  end

  test "denied requests do not link the identity or issue a CLI session", ctx do
    account = Operately.PeopleFixtures.account_fixture()
    page = approval_page(ctx.session, account)
    decide(page, "deny")
    assert %{status: :failed, account_id: nil, failure_reason: "denied"} = CliAuthSession.get_by_id(ctx.session.id)
    refute linked_account()
  end

  test "an expired request cannot link the identity at approval", ctx do
    account = Operately.PeopleFixtures.account_fixture()
    page = approval_page(ctx.session, account)
    ctx.session |> Ecto.Changeset.change(expires_at: ~U[2020-01-01 00:00:00Z]) |> Operately.Repo.update!()
    decide(page, "approve")
    assert %{status: :pending, account_id: nil} = CliAuthSession.get_by_id(ctx.session.id)
    refute linked_account()
  end

  test "an unverified email cannot authorize an existing account", ctx do
    account = Operately.PeopleFixtures.account_fixture()
    callback = oidc_callback(ctx.session, account, false)
    assert redirected_to(callback) == "/cli-login/#{ctx.session.id}/success"
    assert %{status: :failed, account_id: nil, failure_reason: "forbidden"} = CliAuthSession.get_by_id(ctx.session.id)
    refute linked_account()
  end

  defp linked_account do
    Operately.People.AccountIdentity.get_account("https://idp.example.localhost/app/", "cli-sub")
  end

  defp approval_page(session, account) do
    callback = oidc_callback(session, account, true)
    assert redirected_to(callback) == "/cli-login/#{session.id}/approve"
    get(recycle(callback), redirected_to(callback))
  end

  defp oidc_callback(session, account, verified) do
    launch = build_conn() |> init_test_session(%{}) |> get("/cli-login/#{session.id}")
    params = URI.decode_query(URI.parse(redirected_to(launch)).query)
    conn = build_conn() |> init_test_session(get_session(launch))
    conn = OperatelyWeb.AccountOauthController.store_redirect_in_state(%{conn | params: Map.put(params, "provider", "oidc")}, [])

    get(conn, "/accounts/auth/test_oidc", %{
      "iss" => "https://idp.example.localhost/app/",
      "sub" => "cli-sub",
      "email" => account.email,
      "email_verified" => to_string(verified),
      "id_token" => "provider-token"
    })
  end

  defp decide(page, decision) do
    [nonce] = page.resp_body |> Floki.parse_document!() |> Floki.attribute("input[name=nonce]", "value")
    post(recycle(page), page.request_path, %{decision: decision, nonce: nonce})
  end
end
