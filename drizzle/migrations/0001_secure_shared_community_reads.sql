DROP POLICY IF EXISTS "Anyone can view posts" ON public.community_posts;
CREATE POLICY "Authors view own community posts"
ON public.community_posts
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Anyone can view comments" ON public.post_comments;
CREATE POLICY "Authors view own comments"
ON public.post_comments
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Groups viewable by authenticated" ON public.study_groups;
CREATE POLICY "Owners view raw study groups"
ON public.study_groups
FOR SELECT
TO authenticated
USING (auth.uid() = owner_id);

CREATE OR REPLACE FUNCTION public.get_shared_community_posts(_post_type text DEFAULT NULL)
RETURNS TABLE (
  id uuid,
  user_id uuid,
  post_type text,
  title text,
  content text,
  topic text,
  upvotes integer,
  created_at timestamptz,
  updated_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT posts.id, posts.user_id, posts.post_type, posts.title, posts.content,
         posts.topic, posts.upvotes, posts.created_at, posts.updated_at
  FROM public.community_posts AS posts
  WHERE auth.uid() IS NOT NULL
    AND (_post_type IS NULL OR posts.post_type = _post_type)
  ORDER BY posts.created_at DESC;
$$;

CREATE OR REPLACE FUNCTION public.get_shared_post_comments(_post_id uuid)
RETURNS TABLE (
  id uuid,
  post_id uuid,
  user_id uuid,
  content text,
  parent_id uuid,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT comments.id, comments.post_id, comments.user_id, comments.content,
         comments.parent_id, comments.created_at
  FROM public.post_comments AS comments
  WHERE auth.uid() IS NOT NULL
    AND comments.post_id = _post_id
  ORDER BY comments.created_at ASC;
$$;

CREATE OR REPLACE FUNCTION public.get_visible_study_groups()
RETURNS TABLE (
  id uuid,
  name text,
  description text,
  owner_id uuid,
  invite_code text,
  topic text,
  created_at timestamptz,
  updated_at timestamptz,
  member_count bigint
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT groups.id, groups.name, groups.description, groups.owner_id,
         CASE WHEN groups.owner_id = auth.uid() THEN groups.invite_code ELSE NULL END,
         groups.topic, groups.created_at, groups.updated_at,
         (SELECT count(*)::bigint
          FROM public.study_group_members AS members
          WHERE members.group_id = groups.id AND members.status = 'approved')
  FROM public.study_groups AS groups
  WHERE auth.uid() IS NOT NULL
  ORDER BY groups.created_at DESC;
$$;

CREATE OR REPLACE FUNCTION public.join_study_group_by_invite(_invite_code text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  caller_id uuid := auth.uid();
  target_group_id uuid;
BEGIN
  IF caller_id IS NULL THEN
    RAISE EXCEPTION 'Sign in required';
  END IF;

  IF _invite_code IS NULL OR char_length(btrim(_invite_code)) <> 8 THEN
    RAISE EXCEPTION 'Invalid invite code';
  END IF;

  SELECT groups.id INTO target_group_id
  FROM public.study_groups AS groups
  WHERE groups.invite_code = btrim(_invite_code);

  IF target_group_id IS NULL THEN
    RAISE EXCEPTION 'Invalid invite code';
  END IF;

  INSERT INTO public.study_group_members (group_id, user_id, role, status)
  VALUES (target_group_id, caller_id, 'member', 'approved')
  ON CONFLICT (group_id, user_id) DO NOTHING;

  RETURN target_group_id;
END;
$$;

REVOKE ALL ON FUNCTION public.get_shared_community_posts(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_shared_community_posts(text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.get_shared_post_comments(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_shared_post_comments(uuid) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.get_visible_study_groups() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_visible_study_groups() TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.join_study_group_by_invite(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_study_group_by_invite(text) TO authenticated, service_role;