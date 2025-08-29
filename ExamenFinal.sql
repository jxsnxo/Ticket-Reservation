select * from Evenement
select * from ReservationConfirmee
select * from ReservationEnAttente
select * from Client

-- 1. Curseur
-- Utilisez les curseurs afin d'afficher pour chaque enregistrement dans la table "Evenement"

declare @idEvenement int
declare @nomEvenement varchar(20)
declare @nbreBilletsMax int

declare curseurEvenement cursor forward_only for 
	select idEvenement, descr, nombreMaxBillets
	from Evenement

open curseurEvenement

fetch next from curseurEvenement into @idEvenement, @nomEvenement, @nbreBilletsMax

while @@FETCH_STATUS = 0 
begin

declare @nbreBillets int
declare @inscription int
select inscription = count(idEvenement)
from ReservationConfirmee
where idEvenement = @idEvenement
	if (@nbreBillets - @inscription < 0)
		print 'I''l n''y a plus de billets disponibles pour l''evenement : ' + @nomEvenement
	else
		print 'Il y a' +cast(@nbreBillets - @inscription as varchar) + 'billets dans l''evenement : ' + @nomEvenement

fetch next from curseurEvenement into @idEvenement, @nomEvenement, @nbreBillets

end

close curseurEvenement

deallocate curseurEvenement

-- 2. Trigger
-- Créez un trigger qui permet de vérifier s'il y a encore de places disponibles
-- pour chaque nouvelle réservation dans un événement

create or alter trigger placeDisponibles
on Evenement
after insert
as
begin
	declare curseurReservation cursor forward_only for
	select idEvenement, nombreMaxBillets from inserted

	open curseurReservation

	declare @idEvent int
	declare @idClient int

	fetch next from curseurReservation into @idEvent, @idClient

while @@FETCH_STATUS = 0
begin
	declare @totalReservation int
	select @totalReservation =  count (@idClient)
	from inserted
	where idEvenement = @idEvent

	declare @nbreReservations int
	select @nbreReservations = count(idEvenement)
	from ReservationConfirmee

	declare @maxPlaces int
	select @maxPlaces = nombreMaxBillets
	from Evenement
	where idEvenement = @idClient
	
	if (@totalReservation = @maxPlaces)
	begin
		insert into ReservationConfirmee (idEvenement, idClient) values (@idEvent, @idClient)
		print 'La réservation a été ajoutée dans ReservationConfirmee.'
	end
	else
	begin
		insert into ReservationEnAttente (idEvenement, idClient) values (@idEvent, @idClient)
		print 'La réservation a été ajoutée dans ReservationEnAttente.'
	end

	fetch next from curseurReservation into @idEvent, @idClient
end

close curseurReservation

deallocate curseurReservation

end

-- 3. Transaction
-- Créez une transaction qui permet d'annuler la réservation de Dupont pour l'événement No 1 et la remplacer par la première réservation
-- se trouvant dans ReservationEnAttente
set transaction isolation level SERIALIZABLE
begin transaction Annulation
	begin try
	if not exists (select 1 from ReservationConfirmee where idEvenement = 1 and idClient = 1)
		raiserror('La réservation n''existe pas', 16, 1)
delete from ReservationConfirmee
where idEvenement = 1 and idClient = 1

update ReservationEnAttente
set idEvenement = idEvenement + 1
commit transaction

print 'La transaction a été effectuée avec succès'

end try
begin catch
if @@TRANCOUNT > 0
rollback transaction

declare @erreur varchar(30)
set @erreur = ERROR_MESSAGE()
raiserror(@erreur, 16, 1)

end catch


-- 4. Gestion de droits d'accès
-- Créez 3 connexions alain, alice et bob qui permettent d'accéder à la base ExamenFinal
-- Alice aura le droit de lire seulement le contenu de la base
-- Alain aura le droit de lire et de modifier les données des tables (select, insert, update, delete). Il aura aussi le droit d'exécuter
-- les ordres comme create, alter et drop.
-- Bob sera un administrateur de toute l'instance SQL Server.

CREATE LOGIN [alain] WITH PASSWORD='abc.123', DEFAULT_DATABASE=examenFinal
CREATE LOGIN [alice] WITH PASSWORD='abc.123', DEFAULT_DATABASE=examenFinal 
CREATE LOGIN [bob] WITH PASSWORD='abc.123', DEFAULT_DATABASE=master 

USE [examenFinal]
GO
ALTER USER [alain] WITH DEFAULT_SCHEMA=[db_datawriter]
GO

USE [examenFinal]
GO
ALTER USER [alice] WITH DEFAULT_SCHEMA=[db_datareader]
GO

ALTER SERVER ROLE [serveradmin] ADD MEMBER [bob]
GO

-- Comment interdire à alice l'utilisation de SELECT sur la table Client?
deny select
on Client
to alice