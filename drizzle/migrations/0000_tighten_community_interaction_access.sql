DROP POLICY IF EXISTS "Anyone can view upvotes" ON public.post_upvotes;
CREATE POLICY "Users view their own upvotes"
ON public.post_upvotes
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Reactions viewable by everyone" ON public.post_reactions;
CREATE POLICY "Users view their own reactions"
ON public.post_reactions
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Members viewable by everyone" ON public.study_group_members;
CREATE POLICY "Group participants view memberships"
ON public.study_group_members
FOR SELECT
TO authenticated
USING (
  auth.uid() = user_id
  OR public.is_group_owner(group_id, auth.uid())
  OR (status = 'approved' AND public.is_group_member(group_id, auth.uid()))
);

CREATE OR REPLACE FUNCTION public.get_post_reaction_summary(_post_ids uuid[])
RETURNS TABLE (
  post_id uuid,
  reaction_type text,
  reaction_count bigint,
  reacted_by_me boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    r.post_id,
    r.reaction_type,
    count(*)::bigint AS reaction_count,
    bool_or(r.user_id = auth.uid()) AS reacted_by_me
  FROM public.post_reactions AS r
  WHERE auth.uid() IS NOT NULL
    AND r.post_id = ANY(COALESCE(_post_ids, ARRAY[]::uuid[]))
  GROUP BY r.post_id, r.reaction_type;
$$;

REVOKE ALL ON FUNCTION public.get_post_reaction_summary(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_post_reaction_summary(uuid[]) TO authenticated, service_role;