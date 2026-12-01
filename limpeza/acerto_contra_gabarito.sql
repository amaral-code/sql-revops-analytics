-- Pergunta: quanto a limpeza em SQL acerta, comparada ao gabarito do gerador?
-- Por que importa: limpeza sem medida é fé. Precisão diz quanto do que ela
-- marcou estava errado de verdade; recall, quanto do que estava errado ela achou.
-- Técnica: avaliação de classificação em SQL, um bloco por tipo de problema,
-- juntados com UNION ALL.
-- Duplicatas saem antes do resto: a cópia de um cadastro herda a sujeira do
-- original, e o gabarito registra a sujeira só no original.
WITH gabarito AS (
    SELECT record_id, issue, original_value
    FROM bruto.gabarito
    WHERE "table" = 'leads'
),
limpos AS (
    SELECT * FROM bruto.leads_limpos
),
unicos AS (
    SELECT * FROM limpos WHERE duplicado_de IS NULL
),
avaliacao AS (
    SELECT
        'registro duplicado' AS problema, 1 AS ordem,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'duplicate')         AS no_gabarito,
        (SELECT COUNT(*) FROM limpos WHERE duplicado_de IS NOT NULL)      AS marcados,
        (SELECT COUNT(*) FROM limpos AS l JOIN gabarito AS g
           ON g.record_id = l.lead_id AND g.issue = 'duplicate'
          AND g.original_value = l.duplicado_de)                          AS acertos
    UNION ALL
    SELECT 'telefone fora do padrão', 2,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'phone_format'),
        (SELECT COUNT(*) FROM unicos WHERE telefone IS DISTINCT FROM telefone_bruto),
        -- acerto aqui é corrigir: o telefone limpo volta a ser o original
        (SELECT COUNT(*) FROM unicos AS u JOIN gabarito AS g
           ON g.record_id = u.lead_id AND g.issue = 'phone_format'
          AND g.original_value = u.telefone)
    UNION ALL
    SELECT 'espaços sobrando', 3,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'whitespace'),
        (SELECT COUNT(*) FROM unicos WHERE tinha_espacos),
        (SELECT COUNT(*) FROM unicos AS u JOIN gabarito AS g
           ON g.record_id = u.lead_id AND g.issue = 'whitespace'
          AND g.original_value = u.empresa)
    UNION ALL
    SELECT 'e-mail inválido', 4,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'invalid_email'),
        (SELECT COUNT(*) FROM unicos WHERE NOT email_valido),
        (SELECT COUNT(*) FROM unicos AS u JOIN gabarito AS g
           ON g.record_id = u.lead_id AND g.issue = 'invalid_email'
         WHERE NOT u.email_valido)
    UNION ALL
    SELECT 'maiúsculas trocadas', 5,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'casing'),
        (SELECT COUNT(*) FROM unicos WHERE empresa_caixa_suspeita),
        (SELECT COUNT(*) FROM unicos AS u JOIN gabarito AS g
           ON g.record_id = u.lead_id AND g.issue = 'casing'
         WHERE u.empresa_caixa_suspeita)
    UNION ALL
    SELECT 'campo vazio', 6,
        (SELECT COUNT(*) FROM gabarito WHERE issue = 'missing'),
        (SELECT COUNT(*) FROM unicos WHERE setor_faltando),
        (SELECT COUNT(*) FROM unicos AS u JOIN gabarito AS g
           ON g.record_id = u.lead_id AND g.issue = 'missing'
         WHERE u.setor_faltando)
)
SELECT
    problema,
    no_gabarito,
    marcados,
    acertos,
    ROUND(100.0 * acertos / NULLIF(marcados, 0), 1)     AS precisao_pct,
    ROUND(100.0 * acertos / NULLIF(no_gabarito, 0), 1)  AS recall_pct
FROM avaliacao
ORDER BY ordem;
