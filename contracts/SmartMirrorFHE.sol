// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { FHE, euint32, ebool, euint64 } from "@fhevm/solidity/lib/FHE.sol";
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

contract SmartMirrorFHE is SepoliaConfig {
    struct EncryptedBiometricData {
        uint256 id;
        euint32 encryptedHeight;
        euint32 encryptedWeight;
        euint32 encryptedFaceFeatures; // Simplified representation
        euint32 encryptedBodyMeasurements;
        uint256 timestamp;
    }

    struct PersonalizedRecommendation {
        euint32 encryptedHealthScore;
        string recommendation;
        bool isRevealed;
    }

    mapping(address => EncryptedBiometricData[]) private userBiometrics;
    mapping(address => PersonalizedRecommendation) private userRecommendations;
    mapping(uint256 => address) private requestToUser;

    event BiometricDataSubmitted(address indexed user, uint256 timestamp);
    event AnalysisRequested(address indexed user);
    event RecommendationReady(address indexed user);
    event RecommendationRevealed(address indexed user, string recommendation);

    modifier onlyDataOwner() {
        require(userBiometrics[msg.sender].length > 0, "No biometric data");
        _;
    }

    /// @notice Submit encrypted biometric data
    function submitBiometricData(
        euint32 height,
        euint32 weight,
        euint32 faceFeatures,
        euint32 bodyMeasurements
    ) public {
        uint256 newId = userBiometrics[msg.sender].length;
        userBiometrics[msg.sender].push(EncryptedBiometricData({
            id: newId,
            encryptedHeight: height,
            encryptedWeight: weight,
            encryptedFaceFeatures: faceFeatures,
            encryptedBodyMeasurements: bodyMeasurements,
            timestamp: block.timestamp
        }));

        emit BiometricDataSubmitted(msg.sender, block.timestamp);
    }

    /// @notice Request personalized analysis
    function requestPersonalizedAnalysis() public onlyDataOwner {
        require(!userRecommendations[msg.sender].isRevealed, "Already analyzed");

        EncryptedBiometricData[] storage data = userBiometrics[msg.sender];
        bytes32[] memory ciphertexts = new bytes32[](data.length * 4);
        
        for (uint i = 0; i < data.length; i++) {
            ciphertexts[i*4] = FHE.toBytes32(data[i].encryptedHeight);
            ciphertexts[i*4+1] = FHE.toBytes32(data[i].encryptedWeight);
            ciphertexts[i*4+2] = FHE.toBytes32(data[i].encryptedFaceFeatures);
            ciphertexts[i*4+3] = FHE.toBytes32(data[i].encryptedBodyMeasurements);
        }

        uint256 reqId = FHE.requestDecryption(ciphertexts, this.analyzeBiometrics.selector);
        requestToUser[reqId] = msg.sender;

        emit AnalysisRequested(msg.sender);
    }

    /// @notice Analyze biometric data and generate recommendation
    function analyzeBiometrics(
        uint256 requestId,
        bytes memory cleartexts,
        bytes memory proof
    ) public {
        address user = requestToUser[requestId];
        require(user != address(0), "Invalid request");

        FHE.checkSignatures(requestId, cleartexts, proof);

        uint32[] memory values = abi.decode(cleartexts, (uint32[]));
        
        // Calculate health score (simplified example)
        euint32 healthScore = calculateHealthScore(values);

        // Generate recommendation based on health score
        string memory recommendation = generateRecommendation(healthScore);

        userRecommendations[user] = PersonalizedRecommendation({
            encryptedHealthScore: healthScore,
            recommendation: recommendation,
            isRevealed: false
        });

        emit RecommendationReady(user);
    }

    /// @notice Reveal personalized recommendation
    function revealRecommendation() public onlyDataOwner {
        PersonalizedRecommendation storage rec = userRecommendations[msg.sender];
        require(!rec.isRevealed, "Already revealed");

        bytes32[] memory ciphertexts = new bytes32[](1);
        ciphertexts[0] = FHE.toBytes32(rec.encryptedHealthScore);

        uint256 reqId = FHE.requestDecryption(ciphertexts, this.finalizeRecommendation.selector);
        requestToUser[reqId] = msg.sender;
    }

    /// @notice Finalize recommendation reveal
    function finalizeRecommendation(
        uint256 requestId,
        bytes memory cleartexts,
        bytes memory proof
    ) public {
        address user = requestToUser[requestId];
        require(user != address(0), "Invalid request");

        PersonalizedRecommendation storage rec = userRecommendations[user];
        FHE.checkSignatures(requestId, cleartexts, proof);

        rec.isRevealed = true;
        emit RecommendationRevealed(user, rec.recommendation);
    }

    /// @notice Get biometric data count for a user
    function getBiometricDataCount(address user) public view returns (uint256) {
        return userBiometrics[user].length;
    }

    /// @notice Check if recommendation is available
    function hasRecommendation(address user) public view returns (bool) {
        return bytes(userRecommendations[user].recommendation).length > 0;
    }

    /// @notice Internal function to calculate health score
    function calculateHealthScore(uint32[] memory values) private pure returns (euint32) {
        // Simplified health score calculation (real implementation would use FHE ops)
        euint32 score = FHE.asEuint32(0);
        for (uint i = 0; i < values.length; i++) {
            score = FHE.add(score, FHE.asEuint32(values[i]));
        }
        return FHE.div(score, FHE.asEuint32(values.length));
    }

    /// @notice Internal function to generate recommendation
    function generateRecommendation(euint32 healthScore) private pure returns (string memory) {
        // Simplified recommendation generation
        // In real implementation, this would be based on encrypted health analysis
        return "Consider increasing your daily activity level and maintaining a balanced diet";
    }
}