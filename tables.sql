CREATE TABLE Filmai(
    Filmo_id INT NOT NULL PRIMARY KEY GENERATED ALWAYS AS IDENTITY(START WITH 1 INCREMENT BY 1),
    Pavadinimas VARCHAR(100) NOT NULL,
    Metai SMALLINT NOT NULL CHECK(METAI<2025),
    Kalba VARCHAR(100) NOT NULL
);
CREATE UNIQUE INDEX Filmo_pavadinimas_kalba_metai
ON Filmai(Pavadinimas, Kalba, Metai);

CREATE TABLE Klientai(
    Kliento_nr INT NOT NULL PRIMARY KEY GENERATED ALWAYS AS IDENTITY(START WITH 1 INCREMENT BY 1),
    Vardas VARCHAR(50) NOT NULL,
    Pavarde VARCHAR(50) NOT NULL,
    Gimimo_data DATE
);

CREATE TABLE Filmu_diskai(
    Filmo_id INT NOT NULL, 
    Pavadinimas VARCHAR(100) NOT NULL,
    Disko_nr INT NOT NULL PRIMARY KEY GENERATED ALWAYS AS IDENTITY(START WITH 1 INCREMENT BY 1),
    Pasiekiamumas VARCHAR(40) NOT NULL CHECK (Pasiekiamumas IN('Isnuomotas', 'Laisvas')) DEFAULT('Laisvas'), 
    FOREIGN KEY (Filmo_id) REFERENCES Filmai(Filmo_id) ON DELETE CASCADE ON UPDATE CASCADE
	);
CREATE INDEX Id_pavadinimas
ON Filmu_diskai(Filmo_id, Pavadinimas);


CREATE TABLE Nuomos_istorija(
    Nuomos_id INT PRIMARY KEY NOT NULL GENERATED ALWAYS AS IDENTITY(START WITH 1 INCREMENT BY 1),
    Disko_nr INT NOT NULL,
    Kliento_nr INT NOT NULL,
    Isnuomota DATE NOT NULL,
    Grazinti DATE NOT NULL,
    Grazinta VARCHAR(20) NOT NULL CHECK(Grazinta IN('True', 'False')),
    FOREIGN KEY(Disko_nr) REFERENCES Filmu_diskai(Disko_nr),
    FOREIGN KEY(Kliento_nr) REFERENCES Klientai(Kliento_nr)
);

CREATE OR REPLACE VIEW Neisnuomoti_diskai(Pavadinimas, kalba, disko_nr) AS
	WITH L1 AS 
		(SELECT A.Pavadinimas, A.Pasiekiamumas, A.Disko_nr, B.Kalba
		FROM Filmai AS B, Filmu_diskai AS A
		WHERE A.Filmo_id=B.filmo_id)
	SELECT L1.pavadinimas, L1.Kalba, L1.Disko_nr
	FROM L1
	WHERE L1.Pasiekiamumas='Laisvas';

CREATE OR REPLACE VIEW Veluojantys_klientai(nuomos_id, kliento_nr, kliento_vardas, kliento_pavarde, cd_nr, Grazinti_iki) AS
	WITH L2 AS 
		(SELECT A.Nuomos_id, A.Disko_nr, A.Kliento_nr, A.Grazinti, A.Grazinta, B.Vardas, B.pavarde
		FROM Nuomos_istorija AS A, Klientai AS B
		WHERE A.Kliento_nr = B.Kliento_nr)
	SELECT L2.Nuomos_id, L2.Kliento_nr, L2.Vardas, L2.Pavarde, L2.Disko_nr, L2.Grazinti
	FROM L2
	WHERE L2.Grazinti<CURRENT_DATE AND GRAZINTA='False' ;



--Funkcija naujo filmo pridejimui	
CREATE OR REPLACE FUNCTION Prideti_filma(
	p_pavadinimas VARCHAR(100),
	p_metai SMALLINT,
    	p_kalba VARCHAR(100)
)
RETURNS VOID AS $$
BEGIN
	INSERT INTO Filmai(pavadinimas, metai, kalba)
	VALUES (p_pavadinimas, p_metai, p_kalba);
END;
$$
 LANGUAGE plpgsql;


--funkcija skirta prideti naujas jau egzistuojancio filmo disku kopijas
CREATE OR REPLACE FUNCTION Prideti_diska(
	p_filmo_id INT,
	p_pavadinimas VARCHAR(100),
	skaicius INT
)
RETURNS VOID AS $$
DECLARE 
	i INT;
BEGIN
	FOR i IN 1..skaicius LOOP
		INSERT INTO Filmu_diskai(filmo_id, pavadinimas)
		VALUES (p_filmo_id, p_pavadinimas);
	END LOOP;
END;
$$
 LANGUAGE plpgsql;



--funkcija skirta pasalinti diska
CREATE OR REPLACE FUNCTION pasalinti_diska(
	p_disko_nr INT
)
RETURNS VOID AS $$
BEGIN 
	DELETE FROM Filmu_diskai
	WHERE Disko_nr=p_disko_nr;
END;
$$
 LANGUAGE plpgsql;


--funkcija skirta prideti nauja klienta
CREATE OR REPLACE FUNCTION prideti_klienta(
	p_vardas VARCHAR(50),
	p_pavarde VARCHAR(50),
	p_gim_data DATE
)
RETURNS VOID AS $$
BEGIN 
	INSERT INTO klientai(vardas, pavarde, gimimo_data)
	VALUES (p_vardas, p_pavarde, p_gim_data);
END;
$$
 LANGUAGE plpgsql;


--funkcija skirta isnuomoti diska
CREATE OR REPLACE FUNCTION nuomoti_diska(
   	p_disko_nr INT,
    p_kliento_nr INT,
	p_grazinti DATE
)
RETURNS VOID AS $$
DECLARE
    v_filmo_id INT;
BEGIN
    SELECT Filmo_id INTO v_filmo_id
    FROM Filmu_diskai
    WHERE Disko_nr = p_disko_nr;

    UPDATE Filmu_diskai
    SET Pasiekiamumas = 'Isnuomotas', Isnuomota_klientui = p_kliento_nr
    WHERE Disko_nr = p_disko_nr;

    INSERT INTO Nuomos_istorija (Disko_nr, Kliento_nr, Isnuomota, Grazinti, grazinta)
    VALUES (p_disko_nr, p_kliento_nr, CURRENT_DATE, p_Grazinti, 'False');
END;
$$
 LANGUAGE plpgsql;



--funkcija skirta grazinti isnuomota diska
CREATE OR REPLACE FUNCTION grazinti_diska(
	p_nuomos_id INT
)
RETURNS VOID AS $$
DECLARE	
	n_cd_nr INT;
BEGIN
	UPDATE Nuomos_istorija
	SET Grazinta = 'True'
	WHERE nuomos_id=p_nuomos_id;

	SELECT disko_nr INTO n_cd_nr
	FROM Nuomos_istorija
	WHERE Nuomos_id=p_nuomos_id;

	UPDATE Filmu_diskai
	SET Pasiekiamumas = 'Laisvas'
	WHERE disko_nr=n_cd_nr;
END;
$$
 LANGUAGE plpgsql; 


--funkcija skirta pasalinti filma, ja galima atlikti tik kai filmu_diskai lenteleje nera nei vieno disko su tuo paciu filmo_id
CREATE OR REPLACE FUNCTION pasalinti_filma(
	p_filmo_id INT
)
RETURNS VOID AS $$
BEGIN 
	DELETE FROM Filmai
	WHERE Filmo_id=p_filmo_id;
END;
$$
 LANGUAGE plpgsql;


--funkcija parodanti kiek koks klientas issinuomojes disku
CREATE OR REPLACE FUNCTION cd_pas_klientus(
)
RETURNS VOID AS $$
BEGIN
	SELECT Kliento_nr, COUNT(*) AS disku_sk
	FROM Nuomos_istorija
	WHERE Grazinta='False';
END;
$$
 LANGUAGE plpgsql;


--Funkcija skirta istrinti tam tikra isnuomojima
CREATE OR REPLACE FUNCTION Istrinti_nuoma(
	p_nuomos_id INT
)
RETURNS VOID AS $$
BEGIN 
	DELETE FROM nuomos_istorija 
	WHERE Nuomos_id=p_nuomos_id;
END;
$$
 LANGUAGE plpgsql; 



--pasalinti klienta galima tik kai istrinta visa su juo susijusi nuomos istorija
CREATE OR REPLACE FUNCTION Pasalinti_klienta(
	p_kliento_id INT
)
RETURNS VOID AS $$
BEGIN 
	DELETE FROM Klientai
	WHERE Kliento_nr=p_kliento_nr;
END ;
$$
 LANGUAGE plpgsql;