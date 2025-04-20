// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract CertificateManager {
    struct Certificate {
        string id;
        address issuer;
        string issuedTo;
        bytes32 documentHash;
        uint256 issueDate;
        uint256 expiryDate;
        bytes signature;
        string status;
        string metadata;
    }

    // Mappin on cert ID
    mapping(string => Certificate) public certificates;

    // Logging events
    event CertificateIssued(string id, address issuer, string issuedTo);
    event CertificateRevoked(string id, address revokedBy);

    // Only issuer can create a cert
    modifier onlyIssuer(string memory _id) {
        require(certificates[_id].issuer == msg.sender, "Only the issuer can perform this action");
        _;
    }

    function issueCertificate(
        string memory _id,
        string memory _issuedTo,
        bytes32 _documentHash,
        uint256 _expiryDate,
        bytes memory _signature,
        string memory _metadata
    ) public {
        // validator
        require(bytes(certificates[_id].id).length == 0, "Certificate ID already exists");

        // Cert creation
        certificates[_id] = Certificate({
            id: _id,
            issuer: msg.sender,
            issuedTo: _issuedTo,
            documentHash: _documentHash,
            issueDate: block.timestamp,
            expiryDate: _expiryDate,
            signature: _signature,
            status: "valid",
            metadata: _metadata
        });

        emit CertificateIssued(_id, msg.sender, _issuedTo);
    }

    function revokeCertificate(string memory _id) public onlyIssuer(_id) {
        // Cert exists check
        require(bytes(certificates[_id].id).length > 0, "Certificate does not exist");
        require(keccak256(bytes(certificates[_id].status)) == keccak256(bytes("valid")), "Certificate already revoked");

        certificates[_id].status = "revoked";

        emit CertificateRevoked(_id, msg.sender);
    }

    function verifyCertificate(string memory _id) public view returns (
        bool exists,
        bool isValid,
        address issuer,
        string memory issuedTo,
        bytes32 documentHash,
        uint256 issueDate,
        uint256 expiryDate,
        string memory status
    ) {
        Certificate memory cert = certificates[_id];
        exists = bytes(cert.id).length > 0;
        isValid = keccak256(bytes(cert.status)) == keccak256(bytes("valid")) &&
                  (cert.expiryDate == 0 || cert.expiryDate > block.timestamp);

        return (
            exists,
            isValid,
            cert.issuer,
            cert.issuedTo,
            cert.documentHash,
            cert.issueDate,
            cert.expiryDate,
            cert.status
        );
    }
}
