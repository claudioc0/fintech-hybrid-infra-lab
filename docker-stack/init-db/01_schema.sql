-- Schema de demonstração (Operações de Crédito / Cobrança)
-- Nota LGPD: Dados sintéticos e CPF mascarado/hash para evitar exposição de dados pessoais em ambientes de teste.

CREATE TABLE IF NOT EXISTS carteiras_credito (
    id SERIAL PRIMARY KEY,
    codigo_contrato VARCHAR(32) UNIQUE NOT NULL,
    documento_hash CHAR(64) NOT NULL,
    status_acordo VARCHAR(20) NOT NULL CHECK (status_acordo IN ('ABERTO', 'EM_NEGOCIACAO', 'QUITADO', 'CANCELADO')),
    valor_saldo NUMERIC(12, 2) NOT NULL,
    atualizado_em TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS auditoria_acessos (
    id SERIAL PRIMARY KEY,
    usuario_sistema VARCHAR(64) NOT NULL,
    acao VARCHAR(64) NOT NULL,
    origem_ip VARCHAR(45) NOT NULL,
    registrado_em TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO carteiras_credito (codigo_contrato, documento_hash, status_acordo, valor_saldo)
VALUES
    ('CTR-2026-0001', 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', 'EM_NEGOCIACAO', 1850.50),
    ('CTR-2026-0002', '8f434346648f6b96df89dda901c5176b10a6d83961dd3c1ac88b59b2dc327aa4', 'QUITADO', 0.00),
    ('CTR-2026-0003', '2c26b46b68ffc68ff99b453c1d30413413422d706483bfa0f98a5e886266e7ae', 'ABERTO', 4320.00)
ON CONFLICT (codigo_contrato) DO NOTHING;

INSERT INTO auditoria_acessos (usuario_sistema, acao, origem_ip)
VALUES
    ('svc_integracao', 'SYNC_CARTEIRA', '10.10.20.15'),
    ('analista_infra', 'HEALTHCHECK_DB', '10.10.99.10');
