BEGIN READ ONLY;
SELECT 'ai.assistant_conversations' AS relation,count(*) FROM ai.assistant_conversations
UNION ALL SELECT 'ai.assistant_feedback',count(*) FROM ai.assistant_feedback
UNION ALL SELECT 'ai.assistant_knowledge_gaps',count(*) FROM ai.assistant_knowledge_gaps
UNION ALL SELECT 'ai.assistant_learning_candidates',count(*) FROM ai.assistant_learning_candidates
UNION ALL SELECT 'ai.assistant_memory_consent',count(*) FROM ai.assistant_memory_consent
UNION ALL SELECT 'ai.assistant_messages',count(*) FROM ai.assistant_messages
UNION ALL SELECT 'ai.assistant_provider_request_history',count(*) FROM ai.assistant_provider_request_history
UNION ALL SELECT 'ai.assistant_provider_usage_daily',count(*) FROM ai.assistant_provider_usage_daily
UNION ALL SELECT 'ai.conversation_feedback',count(*) FROM ai.conversation_feedback
UNION ALL SELECT 'ai.conversation_patterns',count(*) FROM ai.conversation_patterns
UNION ALL SELECT 'ai.conversations',count(*) FROM ai.conversations
UNION ALL SELECT 'ai.customer_memory',count(*) FROM ai.customer_memory
ORDER BY relation;
COMMIT;
